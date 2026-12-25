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
	var loud: Array[float] = []
	var all_clean := true
	var laid_out := true
	var exported := DirAccess.make_dir_recursive_absolute(VOICE_DIR) == OK
	var heard := {}
	for animal: String in Wardrobe.ANIMALS:
		var person := animal == Talk.PERSON
		var clips: Array = Talk._banks.get(animal, [])
		laid_out = laid_out and clips.size() == (Talk.SLOTS if person else Talk.GULP + 1)
		var energy := 0.0
		var frames := 0
		var peak := 0.0
		for clip: AudioStreamWAV in clips:
			var pcm := clip.data
			var n := pcm.size() / 2
			if not (n > 900 and absi(pcm.decode_s16(0)) <= 40 and absi(pcm.decode_s16(pcm.size() - 2)) <= 40):
				print("  rough edge: %s clip %d, %d samples, %d to %d" % [animal, clips.find(clip), n, pcm.decode_s16(0), pcm.decode_s16(pcm.size() - 2)])
			all_clean = all_clean and n > 900 and absi(pcm.decode_s16(0)) <= 40 and absi(pcm.decode_s16(pcm.size() - 2)) <= 40
			for i in n:
				var v := pcm.decode_s16(i * 2) / 32768.0
				peak = maxf(peak, absf(v))
				energy += v * v
			frames += n
		if peak >= 0.90 or peak <= 0.2:
			print("  %s peaks at %.2f" % [animal, peak])
		all_clean = all_clean and peak < 0.90 and peak > 0.2
		loud.append(linear_to_db(sqrt(energy / frames)))
		if not person:
			var ms := [0, 3, 6].map(func(i: int) -> float: return clips[i].get_length() * 1000.0)
			laid_out = laid_out and ms[0] >= 90.0 and ms[0] < ms[1] and ms[1] < ms[2] and ms[2] <= 920.0 \
				and range(Talk.FIRST_KEY, Talk.GULP + 1).all(func(i: int) -> bool: return clips[i].get_length() <= 0.161)
			print("VOICE %-8s %3.0f, %3.0f and %3.0f ms" % [animal, ms[0], ms[1], ms[2]])
		heard[clips[3].data.slice(0, 4000)] = animal
		exported = _write_voice(Talk.phrase(EXAMPLE, {"animal": animal})) and exported
	check(laid_out, "animals have short, middle and long calls, people their letters")
	check(all_clean, "no clip clicks or clips")
	loud.sort()
	check(loud[-1] - loud[0] <= 9.0, "levels span %.1f dB" % (loud[-1] - loud[0]))
	check(heard.size() == Wardrobe.ANIMALS.size(), "every animal has its own sound")
	check(exported, "wrote all example WAVs")


func _samples(data: PackedByteArray) -> PackedFloat32Array:
	var pcm := PackedFloat32Array()
	pcm.resize(data.size() / 2)
	for i in pcm.size():
		pcm[i] = data.decode_s16(i * 2) / 32768.0
	return pcm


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
	var me_ := {"animal": "human"}
	var cat := {"animal": "cat"}
	var plain := Talk.phrase("malo", me_)
	check(plain.beats.size() == 4 and Talk.phrase("ma lo", me_).duration > plain.duration, "people say every letter, with rests between words")
	var line := Talk.phrase("Hi little wonderful fish, hi", cat)
	var sizes := line.beats.map(func(b: Talk.Beat) -> int: return b.slot / Talk.TAKES)
	check(sizes == [0, 1, 2, 1, 0] and line.beats[0].slot == line.beats[4].slot and line.beats[2].words == "Hi little wonderful", "a cat says one meow per word, longer for longer words: %s" % [sizes])
	var apart := range(1, line.beats.size()).all(func(i: int) -> bool: return line.beats[i].at >= line.beats[i - 1].at + line.beats[i - 1].length * 0.9)
	check(apart and line.duration > 1.2 and line.duration < 3.5, "one after the other, in %.1f s" % line.duration)
	for who: Dictionary in [me_, cat]:
		var flat := Talk.phrase("malo", who)
		var question := Talk.phrase("malo?", who)
		var excited := Talk.phrase("Malo!", who)
		var trailing := Talk.phrase("malo...", who)
		var high := Talk.phrase("malo", {"animal": who.animal, "voice": 3})
		var low := Talk.phrase("malo", {"animal": who.animal, "voice": -3})
		check(question.beats[-1].pitch > flat.beats[-1].pitch and excited.beats[0].pitch > flat.beats[0].pitch
			and excited.beats[0].db > flat.beats[0].db and trailing.beats[-1].db < flat.beats[-1].db
			and high.beats[0].pitch > flat.beats[0].pitch and low.beats[0].pitch < flat.beats[0].pitch,
			"%s: a question rises, capitals lift, excitement bounces and a trail fades" % who.animal)
	var glyphs := Talk.phrase("שָׁלוֹם 30 👋🏽 👩‍👧", me_)
	var hebrew := Talk.phrase("ש", me_)
	check(glyphs.beats.size() == 8 and glyphs.beats[0].slot == hebrew.beats[0].slot
		and glyphs.beats[4].slot == Talk.LETTERS.find("3") and glyphs.beats[7].slot == Talk.POP
		and Talk.phrase("שָׁלוֹם 30 👋🏽 👩‍👧", cat).beats.size() == 4,
		"Hebrew with marks maps steadily, with one pop per emoji")
	var most := 0.0
	var whole := true
	for animal: String in Wardrobe.ANIMALS:
		for voice: int in [-3, 3]:
			var long := Talk.phrase("first " + "island boats blue crabs under wooden piers ".repeat(4) + " last fish", {"animal": animal, "voice": voice})
			var token := Talk.phrase("a".repeat(190) + "😀", {"animal": animal, "voice": voice})
			var dots := Talk.phrase(".".repeat(Chat.MOST), {"animal": animal, "voice": voice})
			var pages := long.beats.filter(func(b: Talk.Beat) -> bool: return not b.words.is_empty())
			most = maxf(most, maxf(long.duration, maxf(token.duration, dots.duration)))
			if not (long.skimmed and long.beats[0].words.begins_with("first") and pages[-1].words.ends_with("fish") and token.skimmed and dots.beats.size() == 1):
				print("  %s at %d: %s, '%s' to '%s', %s, %d" % [animal, voice, long.skimmed, long.beats[0].words, pages[-1].words, token.skimmed, dots.beats.size()])
			whole = whole and long.skimmed and long.beats[0].words.begins_with("first") and pages[-1].words.ends_with("fish") and token.skimmed and dots.beats.size() == 1
	check(whole and most <= 5.4, "long lines skim whole words through the end within %.2f s" % most)
	check(Talk.phrase("hello", {"animal": "oops", "voice": "oops"}).animal == "otter", "a malformed look falls back to the otter")


## Nobody gets half of a joke: a line stands there whole, on as few pages as it takes.
func _pages(look: Dictionary) -> void:
	var font := UiKit.FONT
	var tall := 0
	var split := 0
	var lines := []
	for more: Array in IsleBanter.LINES:
		lines.append_array(more)
	for of: Dictionary in NeighbourWords.LINES.values():
		for said: Variant in of.values():
			lines.append_array(said if said is Array else [said])
	var kept := true
	for line: String in lines:
		var spoken := Talk.phrase(line, look)
		kept = kept and " ".join(spoken.pages) == " ".join(Array(line.split(" ", false)))
		split += int(spoken.pages.size() > 1)
		for page in spoken.pages:
			tall = maxi(tall, roundi(font.get_multiline_string_size(page, HORIZONTAL_ALIGNMENT_CENTER, SpeechBubble.WIDE, 21).y / font.get_height(21)))
	check(kept and tall <= 3, "%d lines stand in their bubbles word for word, in %d rows at most, %d of them on two pages" % [lines.size(), tall, split])
	var long := "One two three four five six seven eight nine ten. ".repeat(4).strip_edges()
	var speech := Speech.new()
	var at := Node3D.new()
	add_child(at)
	at.add_child(speech)
	speech.head = at
	Settings.now.bubbles = true
	speech.say(long, look, -80.0)
	speech.set_process(false)
	var seen := {}
	var turned := 0.0
	var page := speech._page
	for i in 60 * 30:
		if speech._line == null:
			break
		speech._process(1.0 / 60.0)
		if speech._line != null:
			seen[speech.bubble.text] = true
			if speech._page != page:
				page = speech._page
				turned = speech._time if turned == 0.0 else turned
	var whole: Array[String] = Talk.phrase(long, look).pages
	check(whole.size() > 1 and whole.all(func(p: String) -> bool: return seen.has(p)) and turned > 0.05 * whole[0].length() and speech._line == null,
		"a longer one turns its page when the first can have been read (%.1f s for %d letters)" % [turned, whole[0].length()])
	if speech.bubble != null:
		speech.bubble.queue_free()
	at.queue_free()


func _host() -> void:
	_pages({"animal": "cat"})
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
	check(opening == "hello" and mouth_open and mouth_shut, "the first word appears and talking opens and closes")
	# Between two words it is quiet, so listen until something comes through.
	var loud := [0.0]
	await until(func() -> bool:
		loud[0] = maxf(loud[0], _peak())
		return loud[0] > 0.006, 1.2)
	var distant_peak: float = loud[0]
	check(distant_peak > 0.006, "the guest's 3D voice reaches the talk bus (peak %.3f)" % distant_peak)
	Chat.say("send another")
	await until(func() -> bool: return me()._speech != null, 0.3)
	var own := me()._speech
	check(own != null and own._db < speech._db and own._out is AudioStreamPlayer3D, "my chat also speaks, more softly")
	var newer := await until(func() -> bool: return "new words" in _mail and speech.bubble.text == "new", 3.0)
	check(newer and not speech.bubble.text.contains("hello"), "a replacement drops the old line and starts at the first new word")
	if newer:
		var said := speech._line.duration
		await wait(said + 1.2)
		check(speech.bubble.visible and speech.bubble.text == "new words" and other._critter.talking == 0.0 and not speech.voicing(), "all of it stays to be read after the mouth stops")
		await wait(1.6)
		check(not speech.bubble.visible, "and then the bubble goes")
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
	await wait(0.2)
	_capture.clear_buffer()
	_key(KEY_A, "א".unicode_at(0), true)
	await wait(0.13)
	check(_peak() < 0.0001, "holding a key has no repeat babble")
	_key(KEY_BACKSPACE, 0)
	await wait(0.15)
	check(_peak() > 0.001, "backspace plays a softer swallow")
	await wait(0.2)
	_capture.clear_buffer()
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
