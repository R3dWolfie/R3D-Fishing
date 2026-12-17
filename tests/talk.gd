extends Bot
## Animal talk over a real local connection. Run with tools/test.sh talk.

const EXAMPLE := "hello there, nice fish"
const VOICE_DIR := "res://.test_home/voices"
const VOWELS := "aeiou"

var _capture := AudioEffectCapture.new()
var _mail: Array[String] = []
var _sync := ""


func _ready() -> void:
	var role := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	if role != "guest":
		_voices()
		_words()
	await start()
	Engine.max_fps = 60
	Settings.put("chat", true)
	Settings.put("bubbles", true)
	Settings.put("talk_volume", 0.8)
	_capture.buffer_length = 1.0
	var bus := AudioServer.get_bus_index(Talk.BUS)
	var capture_at := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, _capture)
	Chat.heard.connect(func(id: int, _who: String, message: String) -> void:
		if id > 0 and id != Net.my_id():
			_mail.append(message))
	if role == "guest":
		await _guest()
	else:
		await _host()
	AudioServer.remove_bus_effect(bus, capture_at)
	finish()


func _voices() -> void:
	var rms: Array[float] = []
	var peaks: Array[float] = []
	var measures: Array[Vector2] = []
	var all_clean := true
	var exported := DirAccess.make_dir_recursive_absolute(VOICE_DIR) == OK
	for animal: String in Wardrobe.ANIMALS:
		var energy := 0.0
		var frames := 0
		var peak := 0.0
		var clean: bool = Talk._banks.get(animal, []).size() == Talk.SLOTS
		if not clean:
			all_clean = false
			continue
		for slot in Talk.SLOTS:
			var clip := Talk.clip_for(animal, slot)
			var pcm := clip.data
			var n := pcm.size() / 2
			var ms := clip.get_length() * 1000.0
			clean = clean and ms >= 60.0 and ms <= 110.0 and absi(pcm.decode_s16(0)) <= 2 and absi(pcm.decode_s16(pcm.size() - 2)) <= 2
			for i in n:
				var v := pcm.decode_s16(i * 2) / 32768.0
				peak = maxf(peak, absf(v))
				energy += v * v
				if i < 6 or n - i <= 6:
					clean = clean and absf(v) < 0.003
			frames += n
		all_clean = all_clean and clean and peak < 0.99 and peak > 0.35
		rms.append(linear_to_db(sqrt(energy / frames)))
		peaks.append(linear_to_db(peak))
		var pitches := PackedFloat32Array()
		var centre := 0.0
		for vowel: String in VOWELS:
			var clip := Talk.clip_for(animal, Talk.LETTERS.find(vowel))
			var samples := _samples(clip.data)
			pitches.append(_pitch(samples, clip.mix_rate))
			centre += _centroid(samples, clip.mix_rate)
		pitches.sort()
		var measured := Vector2(pitches[2], centre / VOWELS.length())
		measures.append(measured)
		var phrase := Talk.phrase(EXAMPLE, {"animal": animal})
		var ms := Talk.clip_for(animal, 0).get_length() * 1000.0
		print("VOICE %-8s %3.0f Hz %4.0f Hz %3.0f ms %.3f s" % [animal, measured.x, measured.y, ms, phrase.duration])
		exported = _write_voice(phrase) and exported
	check(all_clean, "%d voices each have 39 clean, faded 60–110 ms syllables" % measures.size())
	rms.sort()
	peaks.sort()
	var rms_span := rms[-1] - rms[0]
	var peak_span := peaks[-1] - peaks[0]
	check(rms_span <= 3.0 and peak_span <= 3.0, "levels span %.2f dB RMS and %.2f dB peak" % [rms_span, peak_span])
	var distinct := true
	for i in measures.size():
		for j in range(i):
			var spread := (measures[i] - measures[j]) / Vector2(18.0, 55.0)
			distinct = distinct and spread.length() >= 0.95
	check(distinct, "all voices differ in measured pitch and spectral centre")
	check(exported, "wrote all example WAVs")


func _samples(data: PackedByteArray) -> PackedFloat32Array:
	var pcm := PackedFloat32Array()
	pcm.resize(data.size() / 2)
	for i in pcm.size():
		pcm[i] = data.decode_s16(i * 2) / 32768.0
	return pcm


func _pitch(samples: PackedFloat32Array, rate: int) -> float:
	var best := -1.0
	var best_lag := 0
	var before := -1.0
	var last := -1.0
	for lag in range(28, 232):
		var xy := 0.0
		var xx := 0.0
		var yy := 0.0
		for i in range(roundi(0.012 * rate), samples.size() - roundi(0.016 * rate) - lag):
			var x := samples[i]
			var y := samples[i + lag]
			xy += x * y
			xx += x * x
			yy += y * y
		var score := xy / sqrt(xx * yy)
		if last > before and last > score and last > best:
			best = last
			best_lag = lag - 1
			if last >= 0.68:
				break
		before = last
		last = score
	return float(rate) / maxf(best_lag, 1)


func _centroid(samples: PackedFloat32Array, rate: int) -> float:
	const N := 512
	var start_at := (samples.size() - N) / 2
	var window := PackedFloat32Array()
	window.resize(N)
	for i in N:
		window[i] = samples[start_at + i] * (0.5 - 0.5 * cos(TAU * i / (N - 1)))
	var total := 0.0
	var weighted := 0.0
	# Goertzel power per frequency bin, measured through the middle of the vowel.
	for bin in range(1, N / 2 + 1):
		var coefficient := 2.0 * cos(TAU * bin / N)
		var last := 0.0
		var before := 0.0
		for value: float in window:
			var next := value + coefficient * last - before
			before = last
			last = next
		var power := before * before + last * last - coefficient * last * before
		total += power
		weighted += power * bin * rate / N
	return weighted / total


func _write_voice(phrase: Talk.Phrase) -> bool:
	var rate := Talk.clip_for(phrase.animal, 0).mix_rate
	var out := PackedFloat32Array()
	out.resize(ceili((phrase.duration + 0.12) * rate))
	for beat: Talk.Beat in phrase.beats:
		var samples := _samples(Talk.clip_for(phrase.animal, beat.slot).data)
		var start_at := roundi(beat.at * rate)
		for i in ceili((samples.size() - 1) / beat.pitch):
			var at := i * beat.pitch
			var j := floori(at)
			out[start_at + i] += lerpf(samples[j], samples[j + 1], at - j) * db_to_linear(beat.db - 3.0)
	var bytes := PackedByteArray()
	bytes.resize(out.size() * 2)
	for i in out.size():
		if absf(out[i]) >= 1.0:
			return false
		bytes.encode_s16(i * 2, roundi(out[i] * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	return wav.save_to_wav("%s/%s.wav" % [VOICE_DIR, phrase.animal]) == OK


func _words() -> void:
	var otter := {"animal": "otter"}
	var plain := Talk.phrase("malo", otter)
	var spaced := Talk.phrase("ma lo", otter)
	var fast := Talk.phrase(EXAMPLE, {"animal": "rabbit"})
	var slow := Talk.phrase(EXAMPLE, {"animal": "rhino"})
	check(plain.beats.size() == 4 and spaced.beats.size() == 4 and spaced.duration > plain.duration
		and absf(plain.beats[1].at - plain.step) < 0.001
		and 1.0 / fast.step >= 17.9 and 1.0 / slow.step <= 14.1
		and fast.duration < slow.duration,
		"sentence takes %.2f–%.2f s, with 14–18 letters per second and rests" % [fast.duration, slow.duration])
	var question := Talk.phrase("malo?", otter)
	var excited := Talk.phrase("Malo!", otter)
	var trailing := Talk.phrase("malo...", otter)
	var high := Talk.phrase("malo", {"voice": 3})
	var low := Talk.phrase("malo", {"voice": -3})
	check(question.beats[-1].pitch > plain.beats[-1].pitch and excited.beats[0].pitch > plain.beats[0].pitch
		and excited.beats[0].db > plain.beats[0].db and trailing.beats[-1].db < plain.beats[-1].db
		and high.beats[0].pitch > plain.beats[0].pitch and low.beats[0].pitch < plain.beats[0].pitch,
		"question rises, capitals lift, excitement bounces and a trail fades")
	var glyphs := Talk.phrase("שָׁלוֹם 30 👋🏽 👩‍👧", otter)
	var hebrew := Talk.phrase("ש", otter)
	check(glyphs.beats.size() == 8 and glyphs.beats[0].slot == hebrew.beats[0].slot
		and glyphs.beats[4].slot == Talk.LETTERS.find("3") and glyphs.beats[7].slot == Talk.POP,
		"Hebrew with marks maps steadily, with one pop per emoji")
	var long := Talk.phrase("first " + "island boats blue crabs under wooden piers ".repeat(4) + " last fish", {"animal": "rhino", "voice": -3})
	var token := Talk.phrase("a".repeat(190) + "😀", otter)
	var punctuation := Talk.phrase(".".repeat(Chat.MOST), otter)
	check(long.skimmed and long.duration <= 5.0 and long.beats[0].words.begins_with("first")
		and long.beats[-1].slot == Talk.LETTERS.find("h") and token.skimmed and token.beats.size() == Talk.WORD_SIZE
		and token.beats[-1].slot == Talk.POP and punctuation.duration <= 5.0,
		"long lines skim whole words through the end within %.2f s" % long.duration)
	check(Talk.phrase("hello", {"animal": "oops", "voice": "oops"}).animal == "otter", "a malformed look falls back to the otter")


func _host() -> void:
	await _name_keys()
	Save.player_name = "Talk Host"
	Save.look_of_me = Wardrobe.tidy({"animal": "dragon", "voice": -2})
	var port := 0
	for i in 8:
		port = randi_range(40000, 55000)
		if Net.host({"port": port}) == "":
			break
	check(Net.active, "host opens a loopback server")
	if not Net.active:
		return
	if _sync.is_empty():
		check(false, "run the host and guest together with tools/test.sh talk")
		return
	_send_file("port", str(port))
	var joined := await until(func() -> bool: return world.players.size() == 2, 25.0)
	check(joined, "the guest joins over ENet")
	if not joined:
		return
	var other: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	var heard := await until(func() -> bool: return EXAMPLE in _mail and other._speech != null and other._speech.bubble != null and other._speech.bubble.visible, 10.0)
	check(heard, "guest chat lights a bubble over the guest")
	if not heard:
		return
	var speech := other._speech
	check(speech._line.animal == "cat" and speech._line.beats[0].pitch > 1.1
		and speech._out is AudioStreamPlayer3D and speech._out.get_parent() == other._critter.head,
		"the guest's look and voice pitch drive the player attached to their head")
	var opening := speech.bubble.text
	var mouth_open := await until(func() -> bool: return other._critter.talking > 0.5, 0.35)
	var mouth_shut := await until(func() -> bool: return other._critter.talking < 0.15, 0.35)
	check(opening == "hello" and mouth_open and mouth_shut, "the first word appears and talking opens and closes between syllables")
	await wait(0.19)
	var distant_peak := _peak()
	check(distant_peak > 0.006, "the guest's 3D voice reaches the talk bus (peak %.3f)" % distant_peak)
	Chat.say("send another")
	await until(func() -> bool: return me()._speech != null, 0.3)
	var own := me()._speech
	check(own != null and own._db < speech._db and own._out is AudioStreamPlayer3D, "my chat also speaks, more softly")
	var newer := await until(func() -> bool: return "new words" in _mail and speech.bubble.text == "new", 3.0)
	check(newer and not speech.bubble.text.contains("hello"), "a replacement drops the old line and starts at the first new word")
	if newer:
		await wait(0.7)
		check(speech.bubble.visible and speech.bubble.text == "new words" and other._critter.talking < 0.01, "the last words stay briefly after the mouth stops")
		await wait(1.0)
		check(not speech.bubble.visible and other._critter.talking == 0.0, "the bubble and animation clear after speech")
	Settings.set_person(Net.name_of(other.id), 0.0)
	_capture.clear_buffer()
	Chat._hear(other.id, Net.name_of(other.id), "muted letters")
	await wait(0.25)
	check(speech._playback == null and _peak() < 0.0001, "muted people send no sound to the talk bus")
	Settings.set_person(Net.name_of(other.id), 1.0)
	Chat._hear(other.id, Net.name_of(other.id), "turn down this voice")
	await wait(0.12)
	Settings.put("talk_volume", 0.0)
	await wait(0.1)
	_capture.clear_buffer()
	Talk.sample({"animal": "dragon"})
	Chat._hear(other.id, Net.name_of(other.id), "silent letters")
	await wait(0.2)
	check(speech._playback == null and Talk._preview._line == null and not Talk._keys.playing
		and AudioServer.is_bus_mute(AudioServer.get_bus_index(Talk.BUS)) and _peak() < 0.0001,
		"zero Animal talk stops playback and blocks new speech and previews")
	Settings.put("talk_volume", 0.8)
	Settings.put("chat", false)
	Chat._hear(other.id, Net.name_of(other.id), "chat is off")
	await wait(0.1)
	check(speech._line == null and not speech.bubble.visible, "local chat off also stops speech and bubbles")
	Settings.put("chat", true)
	Net.settings.chat = false
	Chat._hear(other.id, Net.name_of(other.id), "server chat is off")
	check(speech._line == null, "server chat off blocks speech")
	Net.settings.chat = true
	var old := me().global_position
	Net.settings.voice_distance = 3.0
	me().teleport(other.global_position + Vector3(5.0, 0.0, 0.0))
	Chat._hear(other.id, Net.name_of(other.id), "far away")
	check(speech._line == null, "a player beyond the server's voice reach stays silent")
	Net.settings.voice_distance = 32.0
	me().teleport(old)
	Chat.say("all done")
	await _chat_keys()
	await _shop()


func _guest() -> void:
	Save.player_name = "Talk Guest"
	Save.look_of_me = Wardrobe.tidy({"animal": "cat", "voice": 3})
	var port_ready := await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("port")), 35.0)
	check(port_ready, "the host is ready")
	if not port_ready:
		return
	var port := FileAccess.get_file_as_string(_sync.path_join("port")).strip_edges()
	check(Net.join("127.0.0.1:" + port) == "", "guest connects")
	var joined := await until(func() -> bool: return Net.active and world.players.size() == 2, 15.0)
	if not joined:
		check(false, "guest loaded both players")
		return
	await wait(0.35)
	Chat.say(EXAMPLE)
	var host: Player = world.players[1]
	var reply := await until(func() -> bool: return "send another" in _mail and host._speech != null and host._speech.bubble != null and host._speech.bubble.visible, 12.0)
	check(reply and host._speech._line.animal == "dragon", "the host also speaks and shows a bubble on the guest")
	if reply:
		Chat.say("new words")
	check(await until(func() -> bool: return "all done" in _mail, 12.0), "both players finished the chat exchange")


func _name_keys() -> void:
	var field := _field_in(main.menu, "Name")
	check(field != null, "found the real title screen name field")
	if field == null:
		return
	field.grab_focus()
	await wait(0.1)
	_capture.clear_buffer()
	var before := field.text.length()
	_key(KEY_B, "b".unicode_at(0))
	await wait(0.13)
	check(field.text.length() == before + 1 and _peak() > 0.002, "typing into the name makes a quiet sound")
	var hidden := UiKit.field("", "Password")
	hidden.secret = true
	Talk.watch(hidden)
	add_child(hidden)
	hidden.grab_focus()
	_capture.clear_buffer()
	_key(KEY_P, "p".unicode_at(0))
	await wait(0.13)
	check(hidden.text == "p" and _peak() < 0.0001, "a password field stays silent")
	hidden.queue_free()
	var address := UiKit.field("", "Address")
	add_child(address)
	address.grab_focus()
	_capture.clear_buffer()
	_key(KEY_A, "a".unicode_at(0))
	await wait(0.13)
	check(address.text == "a" and _peak() < 0.0001, "an address field stays silent")
	address.queue_free()


func _chat_keys() -> void:
	await wait(1.1)
	var chat: ChatBox = main.hud.chat
	chat.start()
	await wait(0.08)
	_capture.clear_buffer()
	_key(KEY_A, "א".unicode_at(0))
	await wait(0.13)
	check(chat._field.text == "א" and _peak() > 0.002, "a Hebrew key in chat babbles as it is typed")
	await wait(0.08)
	_capture.clear_buffer()
	_key(KEY_A, "א".unicode_at(0), true)
	await wait(0.13)
	check(_peak() < 0.0001, "holding a key has no repeat babble")
	_key(KEY_BACKSPACE, 0)
	await wait(0.15)
	check(_peak() > 0.001, "backspace plays a softer swallow")
	chat._field.clear()
	_key(KEY_SLASH, 47)
	_key(KEY_L, 108)
	await wait(0.14)
	check(_peak() < 0.0001, "chat commands stay quiet while typing")
	chat._field.clear()
	Settings.put("babble_typing", false)
	_key(KEY_B, 98)
	await wait(0.14)
	check(chat._field.text == "b" and _peak() < 0.0001, "turning off typing keeps chat input but plays no sound")
	Settings.put("babble_typing", true)
	chat.stop()
	Talk.sample({"animal": "sheep", "voice": 2})
	await wait(0.25)
	check(Talk._preview._line.animal == "sheep" and _peak() > 0.008, "the character preview plays the requested look")
	Talk._preview.stop()


func _shop() -> void:
	me().teleport(world.scenery.shop_spot + Vector3(0.0, 0.15, 0.0))
	await wait(0.3)
	var voice := world._shop_voice
	check(voice != null and voice.bubble.visible and voice._out.get_parent() == world.scenery.shopkeeper.head,
		"the shopkeeper greets you from behind the counter")
	var cooldown := world._shop_greet_after
	me().teleport(Scenery.SPAWN)
	await wait(0.2)
	me().teleport(world.scenery.shop_spot + Vector3(0.0, 0.15, 0.0))
	await wait(0.2)
	check(cooldown > 0 and world._shop_greet_after == cooldown, "the shopkeeper waits before greeting again")


func _field_in(node: Node, hint: String) -> LineEdit:
	if node is LineEdit and node.placeholder_text == hint:
		return node
	for child in node.get_children():
		var found := _field_in(child, hint)
		if found != null:
			return found
	return null


func _key(code: Key, unicode: int, repeat := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.unicode = unicode
	event.pressed = true
	event.echo = repeat
	get_viewport().push_input(event)


func _peak() -> float:
	var n := _capture.get_frames_available()
	if n == 0:
		return 0.0
	var peak := 0.0
	for frame: Vector2 in _capture.get_buffer(n):
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	return peak


func _send_file(filename: String, content: String) -> void:
	var file := FileAccess.open(_sync.path_join(filename), FileAccess.WRITE)
	file.store_string(content)
	file.close()
