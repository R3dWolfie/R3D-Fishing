extends Node
## Proximity voice. Hold V (or leave it open) and people near you hear you, from
## where you stand, muffled under water and echoing in caves.
##
## 16 kHz, 4 bits a sample (IMA ADPCM): about 8 kB a second per speaker.
## The microphone is only opened once you use it.

signal speaking(id: int, on: bool)

const RATE := 16000
const FRAME := 640               # 40 ms
const LATE := 0.3                # seconds without sound before someone counts as quiet

const STEPS: Array[int] = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const NUDGE: Array[int] = [-1, -1, -1, -1, 2, 4, 6, 8]

var talking := false
var level := 0.0                 # how loud we are right now, 0..1, for the settings page
var testing := false             # hearing ourselves instead of sending
var _echo: AudioStreamPlayer
var _mic: AudioStreamPlayer
var _capture: AudioEffectCapture
var _left := PackedFloat32Array()   # samples at 16 kHz waiting to fill a frame
var _phase := 0.0
var _out_state := [0, 0]
var _hold := 0.0
var _mouths := {}                # id -> {player, playback, quiet, last}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: Array in [["Mic", null], ["VoiceWet", AudioEffectLowPassFilter.new()], ["VoiceCave", AudioEffectReverb.new()]]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus[0])
		AudioServer.set_bus_send(i, "Master")
		if bus[0] == "Mic":
			_capture = AudioEffectCapture.new()
			_capture.buffer_length = 0.4
			AudioServer.add_bus_effect(i, _capture)
			AudioServer.set_bus_mute(i, true)
		else:
			AudioServer.add_bus_effect(i, bus[1])
	(AudioServer.get_bus_effect(AudioServer.get_bus_index("VoiceWet"), 0) as AudioEffectLowPassFilter).cutoff_hz = 750.0
	var echo := AudioServer.get_bus_effect(AudioServer.get_bus_index("VoiceCave"), 0) as AudioEffectReverb
	echo.room_size = 0.7
	echo.wet = 0.3
	Net.ended.connect(func(_r: String) -> void: _quiet())
	Settings.changed.connect(func(key: String) -> void:
		if key == "mic":
			close_mic())


func _quiet() -> void:
	for id: int in _mouths.keys():
		if is_instance_valid(_mouths[id].player):
			_mouths[id].player.queue_free()
	_mouths.clear()
	close_mic()


func open_mic() -> void:
	if _mic != null:
		return
	_mic = AudioStreamPlayer.new()
	_mic.stream = AudioStreamMicrophone.new()
	_mic.bus = "Mic"
	add_child(_mic)
	_mic.play()


func close_mic() -> void:
	if _mic != null:
		_mic.stop()
		_mic.queue_free()
		_mic = null
	if talking:
		talking = false
		speaking.emit(Net.my_id(), false)


func _process(delta: float) -> void:
	_listen(delta)
	var alone := Net.roster.size() < 2 or Net.dedicated
	var want: bool = Net.active and not alone and Settings.now.voice_mode > 0 and Net.rule("voice") == true
	if not want and not testing:
		close_mic()
		return
	var pressed: bool = testing or Settings.now.voice_mode == 2 or Controls.held("voice")
	if pressed:
		open_mic()
	if _mic == null:
		return
	_hold = 0.35 if pressed else maxf(0.0, _hold - delta)
	var n := _capture.get_frames_available()
	if n <= 0:
		return
	var raw := _capture.get_buffer(n)
	if _hold <= 0.0:
		_left.clear()
		if talking:
			talking = false
			speaking.emit(Net.my_id(), false)
		return
	hear_mic(raw, AudioServer.get_mix_rate())


## Takes stereo sound at any rate, sends whole frames on.
func hear_mic(raw: PackedVector2Array, rate: float) -> void:
	var step := rate / RATE
	var gain: float = Settings.now.mic_gain
	var i := _phase
	while i < raw.size() - 1:
		var a := int(i)
		var f := i - a
		_left.append(clampf(lerpf(raw[a].x + raw[a].y, raw[a + 1].x + raw[a + 1].y, f) * 0.5 * gain, -1.0, 1.0))
		i += step
	_phase = maxf(0.0, i - raw.size())
	while _left.size() >= FRAME:
		var frame := _left.slice(0, FRAME)
		_left = _left.slice(FRAME)
		var loud := 0.0
		for s in range(0, FRAME, 4):
			loud += frame[s] * frame[s]
		loud = sqrt(loud / (FRAME / 4.0))
		level = maxf(clampf(sqrt(maxf(0.0, loud - 0.002) / 0.16), 0.0, 1.0), level * 0.7)      # same scale as gate()
		var on := loud > (gate() if Settings.now.voice_mode == 2 else 0.002)
		if on != talking:
			talking = on
			speaking.emit(Net.my_id(), on)
		if on:
			var packed := pack(frame, _out_state)
			if testing:
				_hear_self(unpack(packed))
			else:
				_voice.rpc_id(1, packed)


## How loud something has to be to count as talking, with the mic always on.
static func gate() -> float:
	return 0.002 + Settings.now.mic_gate * Settings.now.mic_gate * 0.16


## The settings page: hear what others would hear.
func test(on: bool) -> void:
	testing = on
	if on:
		_echo = AudioStreamPlayer.new()
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = RATE
		stream.buffer_length = 0.6
		_echo.stream = stream
		add_child(_echo)
		_echo.play()
		var pad := PackedVector2Array()
		pad.resize(RATE / 8)
		_echo.get_stream_playback().push_buffer(pad)
	else:
		# Nothing said during the test may go out to others afterwards.
		close_mic()
		_capture.clear_buffer()
		_left.clear()
		_hold = 0.0
		level = 0.0
		if _echo != null:
			_echo.queue_free()
			_echo = null


func _hear_self(sound: PackedVector2Array) -> void:
	if _echo != null and _echo.get_stream_playback().can_push_buffer(sound.size()):
		_echo.get_stream_playback().push_buffer(sound)


## 4-bit ADPCM. The first bytes carry the state, so a lost packet only costs itself.
static func pack(frame: PackedFloat32Array, state: Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(4 + frame.size() / 2)
	var guess: int = state[0]
	var index: int = state[1]
	out.encode_s16(0, guess)
	out.encode_u8(2, index)
	var byte := 0
	for i in frame.size():
		var want := clampi(int(frame[i] * 32767.0), -32768, 32767)
		var step := STEPS[index]
		var diff := want - guess
		var code := 0
		if diff < 0:
			code = 8
			diff = -diff
		var add := step >> 3
		if diff >= step:
			code |= 4
			diff -= step
			add += step
		if diff >= step >> 1:
			code |= 2
			diff -= step >> 1
			add += step >> 1
		if diff >= step >> 2:
			code |= 1
			add += step >> 2
		guess = clampi(guess - add if code & 8 else guess + add, -32768, 32767)
		index = clampi(index + NUDGE[code & 7], 0, 88)
		if i & 1:
			out[4 + (i >> 1)] = byte | code << 4
		else:
			byte = code
	state[0] = guess
	state[1] = index
	return out


static func unpack(data: PackedByteArray) -> PackedVector2Array:
	var out := PackedVector2Array()
	if data.size() < 5 or data.size() > 4 + FRAME:
		return out
	var guess := data.decode_s16(0)
	var index := clampi(data.decode_u8(2), 0, 88)
	out.resize((data.size() - 4) * 2)
	for i in out.size():
		var b := data[4 + (i >> 1)]
		var code := b >> 4 if i & 1 else b & 15
		var step := STEPS[index]
		var add := step >> 3
		if code & 4:
			add += step
		if code & 2:
			add += step >> 1
		if code & 1:
			add += step >> 2
		guess = clampi(guess - add if code & 8 else guess + add, -32768, 32767)
		index = clampi(index + NUDGE[code & 7], 0, 88)
		var v := guess / 32768.0
		out[i] = Vector2(v, v)
	return out


@rpc("any_peer", "unreliable_ordered", "call_local", 2)
func _voice(data: PackedByteArray) -> void:
	# The host passes it to whoever is near enough to hear.
	var from := Net.sender()
	if not multiplayer.is_server() or not Net.settings.voice or data.size() > 4 + FRAME:
		return
	var speaker: Player = Net._world.players.get(from) if Net._world != null else null
	if speaker == null:
		return
	for id: int in Net._world.players:
		if id != from and Net._world.players[id].global_position.distance_to(speaker.global_position) < float(Net.settings.voice_distance) * 1.25:
			_voice_of.rpc_id(id, from, data)


@rpc("authority", "unreliable_ordered", "call_local", 2)
func _voice_of(from: int, data: PackedByteArray) -> void:
	var world := Net._world
	var who: Player = world.players.get(from) if world != null else null
	if who == null or Settings.now.voice_mode == 0:
		return
	if not _mouths.has(from) or not is_instance_valid(_mouths[from].player):
		var out := AudioStreamPlayer3D.new()
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = RATE
		stream.buffer_length = 0.5
		out.stream = stream
		out.position.y = 1.3
		out.unit_size = 7.0
		who.add_child(out)
		out.play()
		_mouths[from] = {"player": out, "playback": out.get_stream_playback(), "quiet": 99.0, "frames": 0}
	var m: Dictionary = _mouths[from]
	var sound := unpack(data)
	if m.quiet > LATE:
		# A short run-up, so small delays on the way don't make it stutter.
		var pad := PackedVector2Array()
		pad.resize(RATE / 12)
		m.playback.push_buffer(pad)
		speaking.emit(from, true)
	m.quiet = 0.0
	m.frames += 1
	if m.playback.can_push_buffer(sound.size()):
		m.playback.push_buffer(sound)


func _listen(delta: float) -> void:
	var world := Net._world
	for id: int in _mouths.keys():
		var m: Dictionary = _mouths[id]
		if not is_instance_valid(m.player):
			_mouths.erase(id)
			continue
		var was: float = m.quiet
		m.quiet += delta
		if was <= LATE and m.quiet > LATE:
			speaking.emit(id, false)
		if m.quiet > LATE or world == null or world.me == null or not world.players.has(id):
			continue
		var who: Player = world.players[id]
		m.player.max_distance = float(Net.rule("voice_distance"))
		m.player.volume_db = linear_to_db(maxf(Settings.now.voice_volume * Settings.person(Net.name_of(id)), 0.0001)) + 6.0
		var wet: bool = world.me.under != world.base.is_wet(who.eye()) or world.me.under
		m.player.bus = "VoiceWet" if wet else ("VoiceCave" if world.cover_at(who.eye()) > 0.5 else "Master")


func is_speaking(id: int) -> bool:
	return talking if id == Net.my_id() else _mouths.has(id) and _mouths[id].quiet < LATE
