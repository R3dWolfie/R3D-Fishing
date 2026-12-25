extends Node
## What everybody sounds like, and when: shared by players, the shop and previews.
## People babble one syllable per letter. An animal says its own word for every word:
## a short, a middle or a long one. tools/make_talk.py makes the sounds.
## Who picked a singing voice (sing/sing.gd) sings the words they write.

const PERSON := "human"
const LETTERS := "abcdefghijklmnopqrstuvwxyz0123456789"
const POP := 36
const BREATH := 37
const SWALLOW := 38
const SLOTS := 39
## Clips of an animal: seconds each gets in the file, and how many there are.
const ROOMS := [[0.30, 3], [0.56, 3], [0.92, 3], [0.16, 9]]
const TAKES := 3                 # of each call
const FIRST_KEY := 9             # scraps for the keyboard
const KEYS := 8
const GULP := 17                 # a letter taken back
const BUS := "Animal Talk"
const MAX_TIME := 5.0
const MAX_SONG := 9.0
const HELLO := "Hi! What a wonderful fish"
const WORD_SIZE := 20
const PAGE_SIZE := 96            # letters: three short lines in a bubble
const CHAT_WORK_US := 2200

class Beat:
	var at := 0.0
	var slot := POP
	var pitch := 1.0
	var db := 0.0
	var length := 0.1        # how long the mouth takes
	var loud := 0.9          # how far it opens
	var words := ""          # with the first sound of a word: its page up to here
	var page := 0

class Phrase:
	var animal := "otter"
	var beats: Array[Beat] = []
	var pages: Array[String] = []      # what there is to read. Words the voice skims over are in it too
	var duration := 0.0
	var skimmed := false
	var song: Sing                     # sung, not babbled

var _banks: Dictionary[String, Array] = {}
var _glyphs := RegEx.new()
var _words := RegEx.new()
var _letters := RegEx.new()
var _silent := RegEx.new()
var _keys: AudioStreamPlayer
var _preview: Speech
var _pending: Dictionary[int, String] = {}
var _making: Array[Sing] = []
var _hums := {}                  # short notes for the keyboard, of one voice
var paper: ImageTexture


func _ready() -> void:
	set_process(false)
	if GameServer.wanted() or Updates.relaunching:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_glyphs.compile("\\X")
	_words.compile("(*UCP)[^\\s\\p{Cc}]+")
	_letters.compile("[\\p{L}\\p{N}]")
	_silent.compile("^[\\p{C}\\p{M}]+$")
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, BUS)
	AudioServer.set_bus_send(bus, "Master")
	# A group speaking at once leaves room for the rest of the game.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -9.0
	AudioServer.add_bus_effect(bus, limiter)
	Settings._apply("talk_volume")
	Settings.changed.connect(_changed)
	Net.ended.connect(func(_reason: String) -> void:
		_pending.clear())
	for animal: String in Wardrobe.ANIMALS:
		_banks[animal] = _cut(load("res://assets/sounds/talk/%s.wav" % animal), animal)
	paper = _make_paper()
	_keys = AudioStreamPlayer.new()
	_keys.bus = BUS
	_keys.stream = polyphonic()
	add_child(_keys)
	_preview = Speech.new()
	add_child(_preview)


static func _cut(bank: AudioStreamWAV, animal: String) -> Array[AudioStreamWAV]:
	var data := bank.data
	var sizes := PackedInt32Array()
	if animal == PERSON:
		sizes.resize(SLOTS)
		sizes.fill(data.size() / SLOTS)
	else:
		for room: Array in ROOMS:
			for i: int in room[1]:
				sizes.append(floori(room[0] * bank.mix_rate) * 2)
	var clips: Array[AudioStreamWAV] = []
	var at := 0
	for size in sizes:
		# The rest of its room is silence.
		var end := at + size
		while end - 128 > at and data.decode_s16(end - 2) == 0 and data.decode_s16(end - 128) == 0:
			end -= 128
		var clip := AudioStreamWAV.new()
		clip.mix_rate = bank.mix_rate
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.data = data.slice(at, end)
		clips.append(clip)
		at += size
	return clips


func _changed(key: String) -> void:
	if _keys != null and (not enabled() or (key == "babble_typing" and not Settings.now.babble_typing)):
		_keys.stop()


func enabled() -> bool:
	return _keys != null and Settings.now.talk_volume > 0.0 and not Net.dedicated


func polyphonic() -> AudioStreamPolyphonic:
	var stream := AudioStreamPolyphonic.new()
	stream.polyphony = 4
	return stream


func clip_for(animal: String, slot: int) -> AudioStreamWAV:
	return _banks[animal][slot]


func reach() -> float:
	var distance: Variant = Net.rule("voice_distance")
	return maxf(float(distance), 0.0) if (distance is float or distance is int) and is_finite(distance) else 32.0


func chat_on() -> bool:
	return Settings.now.chat and Net.rule("chat") == true


func nearby(world: World, speaker: Player) -> bool:
	if world.me == speaker:
		return true
	var distance := reach()
	return world.me != null and distance > 0.0 and world.me.global_position.distance_squared_to(speaker.global_position) <= distance * distance


func sample(look: Dictionary, words := HELLO, who: Critter = null) -> void:
	if enabled():
		_preview.stop()
		_preview.critter = who
		_preview.say(words if not words.strip_edges().is_empty() else HELLO, look, -18.0)


func end_sample() -> void:
	if _preview != null:
		_preview.stop()
		_preview.critter = null


## The voice gets made beside the game. Speech waits for it, a few frames.
func make(song: Sing) -> void:
	song.start()
	_making.append(song)
	set_process(true)


func queue_chat(world: World, id: int, text: String) -> void:
	var speaker: Player = world.players.get(id) if world != null else null
	if speaker != null and chat_on() and nearby(world, speaker):
		_pending[id] = text
		set_process(true)


func _process(_delta: float) -> void:
	# A burst of messages should leave room for the world to draw a frame.
	var until := Time.get_ticks_usec() + CHAT_WORK_US
	for id: int in _pending.keys():
		var speaker: Player = Net._world.players.get(id)
		var text: String = _pending[id]
		_pending.erase(id)
		if speaker != null:
			speaker.speak(text)
		if Time.get_ticks_usec() >= until:
			break
	_making = _making.filter(func(song: Sing) -> bool: return not song.ready())
	set_process(not _pending.is_empty() or not _making.is_empty())


## Only text fields whose contents can be shared call this.
func watch(field: LineEdit, in_chat := false) -> void:
	field.gui_input.connect(_typing.bind(field, in_chat))


func _typing(event: InputEvent, field: LineEdit, in_chat: bool) -> void:
	if not enabled() or not Settings.now.babble_typing or field.secret or not field.editable:
		return
	if in_chat and (not chat_on() or field.text.strip_edges().begins_with("/")):
		return
	if event is not InputEventKey or not event.pressed or event.echo or event.is_command_or_control_pressed():
		return
	var back: bool = event.keycode == KEY_BACKSPACE
	if back:
		if field.text.is_empty():
			return
	elif event.unicode < 33 or event.unicode == 127 or (in_chat and event.unicode == 47 and field.caret_column <= 1):
		return
	var look := Wardrobe.tidy(Save.look_of_me)
	var glyph := String.chr(event.unicode) if not back else ""
	var slot := SWALLOW if back else _slot(glyph)
	if slot < 0:
		return
	if not look.song.is_empty():
		_hum(look.song, slot, in_chat, back)
		return
	if look.animal != PERSON:
		slot = GULP if back else FIRST_KEY + slot % KEYS
	var high := _capital(glyph)
	var pitch := _personal_pitch(look) * (1.085 if high else 1.0)
	if not _keys.playing:
		_keys.play()
	var playback := _keys.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback != null:
		playback.play_stream(clip_for(look.animal, slot), 0.0,
			(-25.0 if in_chat else -30.0) - (4.0 if back else 0.0) + (1.8 if high else 0.0), pitch)


## A letter in a singing voice: one of five short notes.
func _hum(song: Dictionary, slot: int, in_chat: bool, back: bool) -> void:
	if _hums.get("song") != song:
		_hums = {"song": song.duplicate()}
	var which := slot % 5
	if not _hums.has(which):
		var note := Sing.new(song, "%d" % which)
		note.add([["AA", "IY", "UW", "EH", "OW"][which]], 0.0, false, false)
		note.compose(false)
		_hums[which] = note.render()
	if not _keys.playing:
		_keys.play()
	var playback := _keys.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback != null:
		playback.play_stream(_hums[which], 0.0, (-29.0 if in_chat else -34.0) - (4.0 if back else 0.0), pow(2.0, float(slot % 3) / 6.0) * (0.75 if back else 1.0))


func _slot(glyph: String) -> int:
	if glyph.contains("\u20e3"):
		return POP
	var lower := glyph.to_lower().left(1)
	var slot := LETTERS.find(lower)
	if not lower.is_empty() and slot >= 0:
		return slot
	if _letters.search(glyph) != null:
		return posmod(lower.unicode_at(0) * 17, 26)
	return -1 if _silent.search(glyph) != null else POP


func _capital(glyph: String) -> bool:
	return glyph != glyph.to_lower()


func _personal_pitch(look: Dictionary) -> float:
	return pow(2.0, float(look.voice) / 8.0)


func phrase(text: String, raw_look: Dictionary) -> Phrase:
	var look := Wardrobe.tidy(raw_look)
	var out := Phrase.new()
	out.animal = look.animal
	if not _banks.has(out.animal):
		return out
	text = text.left(Chat.MOST).strip_edges()
	var base := _personal_pitch(look)
	var rehearsal: Sing                # only to see how long the words get
	if not look.song.is_empty():
		out.song = Sing.new(look.song, text)
		rehearsal = Sing.new(look.song, text)
	var words: Array[PackedStringArray] = []
	var times := PackedFloat32Array()
	var cost := 0.0
	var ascii := text.length() == text.to_utf8_buffer().size()
	for word: RegExMatch in _words.search_all(text):
		var glyphs := PackedStringArray()
		if ascii:
			glyphs = word.get_string().split("")
		else:
			for glyph: RegExMatch in _glyphs.search_all(word.get_string()):
				var value := glyph.get_string()
				if _silent.search(value) == null:
					glyphs.append(value)
		if not glyphs.is_empty():
			var said := Phrase.new()
			said.animal = out.animal
			said.song = rehearsal
			var time := _say_word(said, glyphs, 0.0, base)
			words.append(glyphs)
			times.append(time)
			cost += time
	var budget := (MAX_TIME if out.song == null else MAX_SONG) - 0.35
	var third := budget / 3.0
	var used := 0.0
	var at := 0.0
	for i in words.size():
		var glyphs := words[i]
		var next := used + times[i]
		# Say three stretches of whole words, ending at the end of the message.
		var keep := cost <= budget or next <= third or cost - used <= third
		keep = keep or (used >= (cost - third) / 2.0 and next <= (cost + third) / 2.0)
		used = next
		var word := "".join(glyphs)
		if glyphs.size() > WORD_SIZE:
			out.skimmed = true
			word = "".join(glyphs.slice(0, 12)) + "…" + "".join(glyphs.slice(-7))
		if out.pages.is_empty() or out.pages[-1].length() + word.length() + 1 > PAGE_SIZE:
			out.pages.append(word)
		else:
			out.pages[-1] += " " + word
		if not keep:
			out.skimmed = true
			continue
		var first := out.beats.size()
		at = _say_word(out, glyphs, at, base)
		# A line of punctuation alone still needs a little voice and a bubble.
		if first == out.beats.size() and (first == 0 or i == words.size() - 1):
			if out.song != null:
				at = _sing(out, ["HH", "AH", "M"], at, false, true)
			else:
				_add_beat(out, POP if out.animal == PERSON else 0, at, base)
				at += out.beats[-1].length
		if first < out.beats.size():
			out.beats[first].words = out.pages[-1]
			out.beats[first].page = out.pages.size() - 1
	if out.song != null:
		out.song.compose(text.ends_with("?"))
		out.duration = at + 0.15
		return out
	_prosody(out, text)
	if not out.beats.is_empty():
		var last := out.beats[-1]
		out.duration = maxf(at, last.at + clip_for(out.animal, last.slot).get_length() / last.pitch)
	return out


func _add_beat(line: Phrase, slot: int, at: float, pitch: float) -> Beat:
	var beat := Beat.new()
	beat.at = at
	beat.slot = slot
	beat.pitch = pitch * (1.0 + 0.022 * sin(line.beats.size() * 2.4))
	beat.length = clip_for(line.animal, slot).get_length() / beat.pitch
	line.beats.append(beat)
	return beat


## A word in a singing voice. The mouth opens for every vowel.
func _sing(line: Phrase, sounds: PackedStringArray, at: float, caps: bool, breath: bool) -> float:
	var first := line.song.sounds.size()
	var end := line.song.add(sounds, at, caps, breath)
	for i in range(first, line.song.sounds.size()):
		var sound := line.song.sounds[i]
		if Sing.is_vowel(sound.kind):
			var beat := Beat.new()
			beat.at = sound.from if not line.beats.is_empty() else 0.0
			beat.length = sound.to - sound.from + 0.04
			beat.slot = -1
			beat.loud = clampf(sound.loud, 0.5, 1.0)
			line.beats.append(beat)
	return end


## Adds the sounds for one word. Returns when the next one can start.
func _say_word(line: Phrase, glyphs: PackedStringArray, at: float, pitch: float) -> float:
	if line.song != null:
		var word := "".join(glyphs)
		if glyphs.size() > WORD_SIZE:
			word = "".join(glyphs.slice(0, 12)) + "".join(glyphs.slice(-7))
		var ends := glyphs[-1] in [".", "?", "!", "…", ",", ":", ";"]
		var end := _sing(line, SingWords.sounds(word), at, word.length() > 1 and word == word.to_upper() and word != word.to_lower(), ends)
		return end + (0.12 if ends else 0.03) if end > at else at + (0.09 if ends else 0.0)
	if line.animal == PERSON:
		return _spell(line, glyphs, at, pitch)
	var letters := 0
	var capitals := 0
	for glyph: String in glyphs:
		if glyph not in [".", "?", "!", "…", ",", ":", ";"] and _slot(glyph) >= 0:
			letters += 1
			capitals += int(_capital(glyph))
	var rest := 0.09 if glyphs[-1] in [".", "?", "!", "…", ",", ":", ";"] else 0.0
	if letters == 0:
		return at + rest
	# The same word always sounds the same.
	var size := 0 if letters <= 3 else (1 if letters <= 7 else 2)
	var beat := _add_beat(line, size * TAKES + absi("".join(glyphs).to_lower().hash()) % TAKES, at, pitch)
	if capitals > 0:
		beat.pitch *= 1.085
		beat.db += 1.8
	return at + beat.length * 0.94 + 0.035 + rest


func _spell(line: Phrase, glyphs: PackedStringArray, at: float, pitch: float) -> float:
	const STEP := 0.0625
	if glyphs.size() > WORD_SIZE:
		var spread := PackedStringArray()
		for j in WORD_SIZE:
			spread.append(glyphs[roundi(float(j) * (glyphs.size() - 1) / (WORD_SIZE - 1))])
		glyphs = spread
	for glyph: String in glyphs:
		var slot := _slot(glyph)
		if glyph in [".", "?", "!", "…"]:
			at += STEP * 0.50
			continue
		if glyph in [",", ":", ";"]:
			slot = BREATH
		var beat := _add_beat(line, slot, at, pitch)
		beat.length = STEP * 0.92
		if _capital(glyph):
			beat.pitch *= 1.085
			beat.db += 1.8
		if slot == BREATH:
			beat.db -= 7.0
		if slot >= POP:
			beat.loud = 0.35
		at += STEP
	return at + STEP * 0.46


func _prosody(line: Phrase, text: String) -> void:
	var ending := text.right(1)
	var trailing := text.ends_with("...") or ending == "…"
	if ending not in ["?", "!"] and not trailing:
		return
	var count := mini(6 if line.animal == PERSON else 2, line.beats.size())
	for i in count:
		var beat := line.beats[line.beats.size() - count + i]
		var progress := float(i + 1) / count
		if ending == "?":
			beat.pitch *= 1.0 + 0.22 * progress * progress
		elif ending == "!":
			beat.pitch *= 1.0 + (0.16 if i % 2 else 0.06) * progress
			beat.db += 1.1 * progress
		else:
			beat.pitch *= 1.0 - 0.17 * progress
			beat.db -= 8.0 * progress


func _make_paper() -> ImageTexture:
	var img := Image.create(128, 46, false, Image.FORMAT_RGBA8)
	var paper_color := Color("fff3d6")
	var rim := Color("364356")
	for y in img.get_height():
		for x in img.get_width():
			var corner := (Vector2(x, y) - Vector2(63.5, 18.5)).abs() - Vector2(54, 10)
			var distance := corner.max(Vector2.ZERO).length() + minf(maxf(corner.x, corner.y), 0.0) - 8.0
			if y >= 28:
				distance = minf(distance, maxf(absf(x - 64) - (44 - y) * 0.78, y - 43.5))
			var color := paper_color.lerp(rim, clampf(distance + 2.0, 0.0, 1.0))
			color.a = clampf(0.5 - distance, 0.0, 1.0)
			img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)
