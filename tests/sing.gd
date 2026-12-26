extends Bot
## Singing voices: reading, tunes, the knobs, and a friend hearing yours. Run with tools/test.sh sing.

const LINE := "oh no. i clicked one and ate it"

var _sync := ""
var _capture := AudioEffectCapture.new()


func _ready() -> void:
	var role := "host"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	if role == "host":
		_reading()
		_tunes()
		_garbage()
	await start()
	Engine.max_fps = 60
	Settings.put("chat", true)
	Settings.put("bubbles", true)
	Settings.put("talk_volume", 0.8)
	_capture.buffer_length = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(Talk.BUS), _capture)
	if role == "host":
		await _page()
		await _host()
	else:
		await _guest()
	finish()


func _reading() -> void:
	var wrong := PackedStringArray()
	for pair: Array in [["potato", "P AH T EY T OW"], ["knife", "N AY F"], ["Queue", "K Y UW"], ["you're", "Y UH R"], ["otter's", "AA T ER Z"], ["$18", "EY T IY N"], ["blorbo", "B L AO R B OW"],
			["lol", "L AA L"], [":3", "N Y AA"], ["こんにちは", "K OW AH N N IY CH IY HH AA"], ["...", ""], ["🐟", ""], ["—", ""]]:
		var said := " ".join(SingWords.sounds(pair[0]))
		if said != pair[1]:
			wrong.append("%s: %s" % [pair[0], said])
	check(wrong.is_empty(), "words, numbers and chat talk are read right %s" % wrong)
	var silent := PackedStringArray()
	for word: String in ["привет", "שלום", "καλημέρα", "魚", "żółć", "hmmm", "pfffft", "xkcd", "1234567", "a", "I", "R3D", "zzzzzzzz", "e'e'e", "''", "'"]:
		var sounds := SingWords.sounds(word)
		if not Array(sounds).any(Sing.is_vowel) and word.replace("'", "") != "":
			silent.append(word)
		for s in sounds:
			if not (Sing.is_vowel(s) or Sing.HUMS.has(s) or Sing.HISSES.has(s) or Sing.POPS.has(s)):
				silent.append("%s has '%s'" % [word, s])
	check(silent.is_empty(), "nobody's writing stays silent %s" % silent)
	check(SingWords.sounds("sooooo").size() > SingWords.sounds("so").size(), "a long sooooo is a long one")


func _render(song: Dictionary, text := LINE) -> Sing:
	var line := Talk.phrase(text, {"animal": "fox", "song": song})
	line.song.clip = line.song.render()
	return line.song


func _tunes() -> void:
	var clips := {}
	var bad := PackedStringArray()
	var slowest := 0
	for title: String in Sing.SINGERS:
		var from := Time.get_ticks_msec()
		var clip := _render(Sing.SINGERS[title]).clip
		slowest = maxi(slowest, Time.get_ticks_msec() - from)
		var pcm := clip.data
		var peak := 0
		var power := 0.0
		var loud := 0
		var jump := 0
		for i in pcm.size() / 2:
			var v := pcm.decode_s16(i * 2)
			peak = maxi(peak, absi(v))
			if absi(v) > 650:
				power += float(v) * v
				loud += 1
			if i > 0 and i < 2000:
				jump = maxi(jump, absi(v - pcm.decode_s16(i * 2 - 2)))
		var level := sqrt(power / maxi(loud, 1)) / 32768.0
		if peak > 32000 or level < 0.15 or level > 0.33 or absi(pcm.decode_s16(0)) > 200 or absi(pcm.decode_s16(pcm.size() - 2)) > 900:
			bad.append("%s peak %d, level %.2f, ends %d %d" % [title, peak, level, pcm.decode_s16(0), pcm.decode_s16(pcm.size() - 2)])
		clips[title] = pcm
	check(bad.is_empty(), "all %d singers are as loud as each other, without clicks at the ends (slowest took %d ms) %s" % [clips.size(), slowest, bad])
	var twins := 0
	for a: String in clips:
		for b: String in clips:
			twins += int(a < b and clips[a] == clips[b])
	check(twins == 0 and _render(Sing.SINGERS.Star).clip.data == clips.Star, "every one is different, and sings the same line the same way twice")
	# Every knob does something.
	var base := Sing.tidy(Sing.SINGERS.Star)
	var dead := PackedStringArray()
	for key: String in Sing.KNOBS:
		var other := base.duplicate()
		other[key] = 0 if base[key] > 0 else Sing.KNOBS[key][0]
		if _render(other).clip.data == clips.Star:
			dead.append(key)
	for key: String in ["friends", "mood"]:
		var other := base.duplicate()
		other[key] = 2
		if _render(other).clip.data == clips.Star:
			dead.append(key)
	check(dead.is_empty(), "every knob can be heard %s" % dead)
	var ask := _vowels(_render(base, "you ate one?"))
	var say := _vowels(_render(base, "you ate one."))
	check(ask[-1] > say[-1], "a question goes up at the end")
	var long := Talk.phrase("first a very long story about fish and boats and the sea and then some more. ".repeat(6).left(Chat.MOST), {"animal": "fox", "song": base})
	check(long.duration <= Talk.MAX_SONG + 0.3 and long.duration > 4.0, "a long message is sung in %.1f s" % long.duration)
	check(Talk.phrase("...", {"song": base}).beats.size() == 1 and Talk.phrase("🐟", {"song": base}).beats.size() == 1, "a line without words still gets a hum")
	var line := Talk.phrase("hello there, nice fish", {"song": base})
	var words := line.beats.filter(func(b: Talk.Beat) -> bool: return not b.words.is_empty()).map(func(b: Talk.Beat) -> String: return b.words)
	check(words == ["hello", "hello there,", "hello there, nice", "hello there, nice fish"], "the words come up as they're sung %s" % [words])


func _vowels(song: Sing) -> Array:
	return song.sounds.filter(func(s: Sing.Sound) -> bool: return Sing.is_vowel(s.kind)).map(func(s: Sing.Sound) -> float: return s.note)


func _garbage() -> void:
	var odd := Sing.tidy({"high": 9999, "size": -4, "tune": "loud", "pace": NAN, "friends": 77, "mood": [], "extra": 5})
	check(odd.high == 20 and odd.size == 0 and odd.tune == 5 and odd.pace == 5 and odd.friends == Sing.FRIENDS.size() - 1 and odd.mood == 0 and not odd.has("extra"), "nonsense from the network becomes a proper voice")
	check(Sing.tidy(null).is_empty() and Sing.tidy({}).is_empty() and Sing.tidy([1]).is_empty() and Wardrobe.tidy({"animal": "cat"}).song.is_empty(), "nothing means the animal's own sounds")
	for i in 40:
		var song := Sing.surprise()
		if song != Sing.tidy(song):
			check(false, "a surprise voice is a proper one")
			return
	var most := {"high": 20, "size": 10, "tune": 10, "pace": 0, "slide": 10, "bright": 10, "wobble": 10, "shake": 10, "air": 10, "nose": 10, "growl": 10, "tin": 10, "retro": 10, "echo": 10, "friends": 6, "mood": 2}
	var least := {}
	for key: String in most:
		least[key] = 0
	for song: Dictionary in [most, least]:
		var pcm := _render(song, "WHAT IS THIS NOISE?!").clip.data
		var sum := 0.0
		for i in range(0, pcm.size() / 2, 7):
			sum += absi(pcm.decode_s16(i * 2))
		if sum <= 0.0 or is_nan(sum):
			check(false, "all knobs at one end still sing")
			return
	check(true, "all knobs at either end still sing")


func _page() -> void:
	Save.look_of_me = Wardrobe.tidy({"animal": "fox", "voice": 1})
	main.menu._character()
	var page: CharacterPage = main.menu._root.find_children("*", "CharacterPage", true, false)[0]
	page.select_tab("voice")
	await wait(0.1)
	var voice := page._voice
	check(voice._animal.visible and not voice._singing.visible and voice._high.value == 1.0, "the Voice tab starts with what you have")
	voice._kinds[1].pressed.emit()
	await wait(0.1)
	check(not Save.look_of_me.song.is_empty() and voice._singing.visible, "one press and you sing")
	voice._singers.Rock.pressed.emit()
	voice._knobs.growl.value = 3
	voice._friends[2].pressed.emit()
	check(Save.look_of_me.song.growl == 3 and Save.look_of_me.song.friends == 2 and Save.look_of_me.song.high == Sing.SINGERS.Rock.high, "a ready singer, then your own changes to it")
	check(await until(func() -> bool: return Talk._preview.voicing() and page._model.talking > 0.2, 2.0), "you hear it when the knob rests, and your animal sings along")
	voice.try_line.text = "la la la"
	voice.listen()
	check(await until(func() -> bool: return Talk._preview._line != null and Talk._preview._line.beats.size() == 3, 1.0), "it sings what you write")
	var frame: Control = main.menu._root.get_child(0).get_child(0)
	check(frame.size == Menu.SIZE and frame.get_global_rect().encloses(page.get_global_rect()) and page._list.size.x <= page._scroll.size.x, "the page fits in 900 x 600")
	var mine: Dictionary = Save.look_of_me.song.duplicate()
	page.select_tab("animal")
	page._choose_animal("cat")
	page._surprise()
	check(Save.look_of_me.song == mine, "another animal keeps your voice")
	page.select_tab("voice")
	page._surprise()
	check(Save.look_of_me.song != mine and not Save.look_of_me.song.is_empty(), "the dice on this tab only throws a voice")
	mine = Save.look_of_me.song.duplicate()
	Save.store()
	var again: Node = Save.get_script().new()
	again.path = Save.path
	again.load_file()
	check(again.look_of_me.song == mine, "the voice is still yours after closing the game")
	again.free()
	page._voice._kinds[0].pressed.emit()
	check(Save.look_of_me.song.is_empty(), "and back to your animal's own sounds")
	main.menu._title()
	await wait(0.1)
	check(Talk._preview._line == null, "leaving the page ends the song")


func _host() -> void:
	Save.player_name = "Hazel"
	Save.look_of_me = Wardrobe.tidy({"animal": "fox", "song": Sing.SINGERS.Leek})
	check(Net.host({"port": coop_port(42731)}) == "", "host opens a world")
	FileAccess.open(_sync.path_join("port"), FileAccess.WRITE).store_string(str(coop_port(42731)))
	if not await until(func() -> bool: return world.players.size() == 2, 30.0):
		check(false, "the guest joins")
		return
	var other: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	check(await until(func() -> bool: return other._speech != null and other._speech._line != null and other._speech._line.song != null, 15.0), "a friend's line is a song here")
	if other._speech == null or other._speech._line == null:
		return
	check(other._critter.look.song == Sing.tidy(Sing.SINGERS.Baguette), "in the voice they picked")
	await until(func() -> bool: return other._speech.bubble != null and other._speech.bubble.visible, 1.0)
	var loud := [0.0]
	_capture.clear_buffer()
	await until(func() -> bool:
		loud[0] = maxf(loud[0], _peak())
		return loud[0] > 0.01, 2.0)
	check(loud[0] > 0.01 and other._speech.bubble.visible, "it can be heard, with the words over their head (peak %.3f)" % loud[0])
	Chat.say("all done")
	await wait(1.5)


func _guest() -> void:
	Save.player_name = "Moss"
	Save.look_of_me = Wardrobe.tidy({"animal": "otter", "song": Sing.SINGERS.Baguette})
	if not await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("port")), 60.0):
		check(false, "the host is ready")
		return
	check(Net.join("127.0.0.1:%d" % coop_port(42731)) == "", "guest connects")
	if not await until(func() -> bool: return Net.active and world.players.size() == 2, 20.0):
		check(false, "guest sees both")
		return
	await wait(0.6)
	Chat.say(LINE)
	var done := [false]
	Chat.heard.connect(func(id: int, _who: String, text: String) -> void: done[0] = done[0] or id == 1 and text == "all done")
	check(await until(func() -> bool: return done[0], 25.0), "both heard each other")


func _peak() -> float:
	var most := 0.0
	for frame in _capture.get_buffer(_capture.get_frames_available()):
		most = maxf(most, maxf(absf(frame.x), absf(frame.y)))
	return most
