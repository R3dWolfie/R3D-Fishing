extends Node
## The generated syllables and the timing shared by players, the shop and previews.

const LETTERS := "abcdefghijklmnopqrstuvwxyz0123456789"
const POP := 36
const BREATH := 37
const SWALLOW := 38
const SLOTS := 39
const BUS := "Animal Talk"
const MAX_TIME := 5.0
const WORD_SIZE := 20
const PAGE_SIZE := 28
const CHAT_WORK_US := 2200

class Beat:
	var at := 0.0
	var slot := POP
	var pitch := 1.0
	var db := 0.0
	var words := ""

class Phrase:
	var animal := "otter"
	var beats: Array[Beat] = []
	var duration := 0.0
	var step := 0.0
	var skimmed := false

var _banks: Dictionary[String, Array] = {}
var _glyphs := RegEx.new()
var _words := RegEx.new()
var _letters := RegEx.new()
var _silent := RegEx.new()
var _keys: AudioStreamPlayer
var _preview: Speech
var _pending: Dictionary[int, String] = {}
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
		_pending.clear()
		set_process(false))
	for animal: String in Wardrobe.ANIMALS:
		var bank: AudioStreamWAV = load("res://assets/sounds/talk/%s.wav" % animal)
		var data := bank.data
		var size := data.size() / SLOTS
		var clips: Array[AudioStreamWAV] = []
		for i in SLOTS:
			var clip := AudioStreamWAV.new()
			clip.mix_rate = bank.mix_rate
			clip.format = AudioStreamWAV.FORMAT_16_BITS
			clip.data = data.slice(i * size, (i + 1) * size)
			clips.append(clip)
		_banks[animal] = clips
	paper = _make_paper()
	_keys = AudioStreamPlayer.new()
	_keys.bus = BUS
	_keys.stream = polyphonic()
	add_child(_keys)
	_preview = Speech.new()
	add_child(_preview)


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


func sample(look: Dictionary) -> void:
	if enabled():
		_preview.say("Maloop deya", look, -18.0)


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
	set_process(not _pending.is_empty())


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
	var high := _capital(glyph)
	var pitch := _personal_pitch(look) * (1.085 if high else 1.0)
	if not _keys.playing:
		_keys.play()
	var playback := _keys.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback != null:
		playback.play_stream(clip_for(look.animal, slot), 0.0,
			(-25.0 if in_chat else -30.0) - (4.0 if back else 0.0) + (1.8 if high else 0.0), pitch)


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
	return pow(2.0, float(look.voice) / 12.0)


func phrase(text: String, raw_look: Dictionary) -> Phrase:
	var look := Wardrobe.tidy(raw_look)
	var out := Phrase.new()
	out.animal = look.animal
	if not _banks.has(out.animal):
		return out
	var length := clip_for(out.animal, 0).get_length()
	out.step = 1.0 / lerpf(18.0, 14.0, inverse_lerp(0.066, 0.105, length))
	text = text.left(Chat.MOST).strip_edges()
	var words: Array[PackedStringArray] = []
	var cost := 0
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
			words.append(glyphs)
			cost += mini(glyphs.size(), WORD_SIZE) + 1
	var budget := floori((MAX_TIME - 0.20) / out.step)
	var third := budget / 3
	var used := 0
	var last_word := -1
	var page := ""
	var at := 0.0
	var base := _personal_pitch(look)
	for i in words.size():
		var glyphs := words[i]
		var next := used + mini(glyphs.size(), WORD_SIZE) + 1
		# Read three stretches of whole words, ending at the end of the message.
		var keep := cost <= budget or next <= third or cost - used <= third
		keep = keep or (used >= (cost - third) / 2 and next <= (cost + third) / 2)
		used = next
		if not keep:
			out.skimmed = true
			continue
		var word := "".join(glyphs)
		if glyphs.size() > WORD_SIZE:
			out.skimmed = true
			word = "".join(glyphs.slice(0, 12)) + "…" + "".join(glyphs.slice(-7))
			var spread := PackedStringArray()
			for j in WORD_SIZE:
				spread.append(glyphs[roundi(float(j) * (glyphs.size() - 1) / (WORD_SIZE - 1))])
			glyphs = spread
		if last_word >= 0:
			at += out.step * 0.46
		if i > last_word + 1:
			word = "… " + word
		last_word = i
		page = word if page.length() + word.length() + 1 > PAGE_SIZE or page.is_empty() else page + " " + word
		var first := true
		for glyph: String in glyphs:
			var slot := _slot(glyph)
			if glyph in [".", "?", "!", "…"]:
				at += out.step * 0.50
				continue
			if glyph in [",", ":", ";"]:
				slot = BREATH
			var beat := Beat.new()
			beat.at = at
			beat.slot = slot
			beat.pitch = base * (1.0 + 0.022 * sin(out.beats.size() * 2.4))
			if _capital(glyph):
				beat.pitch *= 1.085
				beat.db += 1.8
			if slot == BREATH:
				beat.db -= 7.0
			if first:
				beat.words = page
				first = false
			out.beats.append(beat)
			at += out.step
		# A line of punctuation alone still needs a little voice and a bubble.
		if first:
			var beat := Beat.new()
			beat.at = at
			beat.words = page
			beat.pitch = base
			out.beats.append(beat)
	_prosody(out, text)
	out.duration = at
	if not out.beats.is_empty():
		var last := out.beats[-1]
		out.duration = maxf(at, last.at + clip_for(out.animal, last.slot).get_length() / last.pitch)
	return out


func _prosody(line: Phrase, text: String) -> void:
	var ending := text.right(1)
	var trailing := text.ends_with("...") or ending == "…"
	if ending not in ["?", "!"] and not trailing:
		return
	var count := mini(6, line.beats.size())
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
