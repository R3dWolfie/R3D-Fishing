extends Node
## Plays the sounds in assets/sounds by name.

const NAMES := ["kitchen_sizzle", "kitchen_bubble", "kitchen_chop", "kitchen_flip", "duck_talk", "otter_chirp", "bee_hum", "manta_call", "sip", "acorn_wash", "walnut_pedal", "walnut_bubbles", "walnut_wood", "walnut_bell", "spin", "router", "print", "brush", "squeak", "song", "drip", "build", "chop", "clink", "crumble", "door", "eat", "pickup", "pour", "saw", "treefall", "bite", "cast", "chomp", "click", "coin", "creak", "gasp", "jingle", "plop", "reel", "roar", "snap", "splash", "step", "tick", "knock", "paws", "hug", "shutter", "smoker_mutter", "shell_chime", "wind_key", "nut_knock", "pier_bell", "rod_bell", "umbrella", "hazel_burst", "fit_click", "echo_hum", "pot_burp", "jar_fill", "spring_murmur", "gulp", "kelp_cut", "cafe_bell", "market_bell", "pin", "ask", "kiss", "reef_creak", "reef_gurgle", "reef_whoosh", "night_bloom", "night_card", "night_hush", "night_reply", "wrap", "tear", "unwrap", "rattle", "needle", "skip", "skip_sink", "kite_up", "kite_tug", "crumpet_hum1", "crumpet_hum2", "crumpet_yawn", "crumpet_chew", "crumpet_sneeze", "crumpet_snore", "crumpet_small", "scoop_press", "scoop_scoop", "scoop_churn", "show_curtain", "show_clap", "show_clap_few", "clock_strike"] \
	+ ["snow_pick", "snow_roll", "snow_pat", "snow_puff", "snow_bump", "snow_slide", "sauna_hiss", "sauna_wood", "zip_whirr", "zip_click", "balloon_burn", "balloon_vent", "balloon_creak", "balloon_poof", "star_join", "little_chirp", "little_purr", "little_yum", "little_bucket", "deed", "deed_crack"] \
	+ ["trick_puff", "trick_hiss", "trick_whizz", "trick_thump", "trick_huff", "trick_grumble", "trick_pling", "trick_peek", "trick_burst", "trick_pop", "trick_roll", "trick_flap", "old_whistle", "old_heave"] \
	+ ["toy_reach", "toy_snip", "toy_dig", "toy_shower", "toy_peep", "toy_oh", "toy_yawn"] \
	+ ["own_purr"] \
	+ ["print_squirt", "print_scrape", "print_loose"] \
	+ ["cable_click", "cable_plug", "cable_lamp"] \
	+ ["brass_chisel", "brass_chatter", "brass_ratchet", "brass_sweep", "brass_bell", "brass_top", "brass_rock", "brass_puff", "claw_motor", "claw_clack", "claw_win", "claw_aww"] \
	+ ["fair_stop", "fair_bell", "fair_coin", "arcade_blip", "arcade_catch", "arcade_ouch", "arcade_score", "arcade_shove", "arcade_bump", "arcade_hop", "arcade_splash", "arcade_wave", "arcade_over"] \
	+ ["coffee_grind"]

## What to write down for people who turned captions on.
const CAPTIONS := {"coffee_grind": "a coffee machine grinds beans", "cable_plug": "a plug goes in and hums", "clock_strike": "a tall clock strikes", "pier_bell": "a bell rings on a pier", "rod_bell": "the bell on a rod holder jingles", "duck_talk": "a duck murmurs", "otter_chirp": "an otter chirps", "bee_hum": "bees hum softly", "manta_call": "a manta calls softly", "walnut_wood": "the wooden hull creaks", "walnut_bell": "the dock bell rings", "bite": "a fish bites", "creak": "the line strains", "snap": "the line snaps", "song": Lurker.NAME + " sings", "roar": "something roars", "chomp": "jaws snap shut", "treefall": "a tree falls", "gasp": "a deep breath", "door": "a door moves", "knock": "someone knocks on a door", "smoker_mutter": "a smoker mutters like a kettle", "shell_chime": "a shell opens", "echo_hum": "the echo shell hums", "hazel_burst": "a small ship rushes ahead", "pot_burp": "the scrap pot burps", "spring_murmur": "warm water bubbles", "gulp": "a breath from the bubbles", "cafe_bell": "a counter bell rings", "market_bell": "a small boat bell rings", "reef_creak": "the glass creaks softly", "reef_whoosh": "water rushes through a chute", "night_bloom": "a slow firework opens", "night_hush": "something small pulls in its head", "night_reply": "the squid chirp back", "tear": "paper tears", "unwrap": "a present pops open", "rattle": "something rattles in a box", "crumpet_hum1": "something old hums far away", "crumpet_hum2": "it hums on", "crumpet_yawn": "a very big yawn", "crumpet_sneeze": "a very big sneeze", "crumpet_snore": "Crumpet snores", "show_clap": "people clap", "show_clap_few": "somebody claps", "show_curtain": "a curtain moves", "balloon_burn": "a flame whooshes overhead", "balloon_poof": "a sandbag lands softly", "little_chirp": "a small chirp", "little_purr": "a small purr", "little_bucket": "something splashes in a bucket", "dawn_flap": "the sail falls slack", "dawn_rush": "many small fish dart off", "dawn_out": "the lamp goes out", "dawn_low": "a deep, warm hum", "dawn_gulls": "gulls", "trick_whizz": "a fish lets out all its air", "trick_huff": "a fish snorts", "trick_grumble": "a fish grumbles", "trick_pling": "a knot springs open", "trick_peek": "a small surprised noise", "trick_burst": "something bursts softly", "old_whistle": "a kettle whistles in the water", "old_heave": "small voices heave", "own_purr": "a plant purrs", "wind_key": "a key turns", "toy_yawn": "a small tin yawn", "toy_peep": "a tin toy peeps", "toy_dig": "somebody digs softly", "print_loose": "a print squeaks and wobbles", "tractor_horn": "a small horn toots", "post_gull": "a gull calls twice", "brass_bell": "a small bell rings", "claw_win": "the claw machine plays a small tune", "claw_aww": "something falls back in the claw machine", "fair_bell": "a small bell rings at the ferris wheel", "fair_stop": "the ferris wheel stops", "arcade_over": "an arcade game is over"}

signal captioned(text: String)

var _streams := {}
var _flat: Array[AudioStreamPlayer] = []
var _next := 0
var _waves := AudioStreamPlayer.new()
var _deep := AudioStreamPlayer.new()
var _wind := AudioStreamPlayer.new()
var _leaves := AudioStreamPlayer.new()
var _heart := AudioStreamPlayer.new()
var _tunes := {"calm_day": AudioStreamPlayer.new(), "calm_night": AudioStreamPlayer.new(), "calm_deep": AudioStreamPlayer.new()}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "Effects", "Nature"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for n: String in NAMES + DawnView.SOUNDS + Goods.SOUNDS + FieldData.SOUNDS:
		_streams[n] = load("res://assets/sounds/%s.wav" % n)
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		_flat.append(p)
	for pair: Array in [[_waves, "waves"], [_deep, "deep"], [_wind, "wind"], [_leaves, "wind_rustle"], [_heart, "heart"], [_tunes.calm_day, "calm_day"], [_tunes.calm_night, "calm_night"], [_tunes.calm_deep, "calm_deep"]]:
		var s: AudioStreamWAV = load("res://assets/sounds/%s.wav" % pair[1])
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		pair[0].stream = s
		pair[0].volume_db = -60.0
		pair[0].bus = "Music" if pair[0] in _tunes.values() else ("Effects" if pair[0] == _heart else "Nature")
		add_child(pair[0])
		pair[0].play()
	for key: String in ["volume", "music", "effects", "nature"]:
		Settings._apply(key)


func _exit_tree() -> void:
	_wind.stop()
	_leaves.stop()


func _caption(sound: String) -> void:
	if Settings.now.captions and CAPTIONS.has(sound):
		captioned.emit(CAPTIONS[sound])


func play(sound: String, db := 0.0, pitch := 1.0) -> void:
	SeaRipples.heard(sound, Vector3.INF, db)
	var p := _flat[_next]
	_next = (_next + 1) % _flat.size()
	p.stream = _streams[sound]
	p.volume_db = db - 4.0
	p.pitch_scale = pitch
	p.play()
	_caption(sound)


func play_at(sound: String, at: Vector3, db := 0.0, pitch := 1.0, reach := 40.0) -> void:
	SeaRipples.heard(sound, at, db)
	var ear := get_viewport().get_camera_3d()
	if ear != null and ear.global_position.distance_to(at) < reach * 0.8:
		_caption(sound)
	var p := AudioStreamPlayer3D.new()
	p.bus = "Nature" if sound in ["drip", "duck_talk", "otter_chirp", "bee_hum"] else "Effects"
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
	_waves.volume_db = lerpf(_waves.volume_db, -60.0 if depth > 0.0 else -19.0 - 17.0 * Great.calm - 30.0 * CalmPatch.near, k)
	_deep.volume_db = lerpf(_deep.volume_db, lerpf(-20.0, -9.0, clampf(depth / 45.0, 0.0, 1.0)) if depth > 0.0 else -60.0, k)
	_heart.volume_db = lerpf(_heart.volume_db, lerpf(-40.0, -5.0, fear) if fear > 0.02 else -60.0, k)


func wind_ambience(strength: float, indoors: bool, wet: bool, delta: float) -> void:
	var fade := 1.0 - exp(-3.5 * delta)
	var gust := clampf(strength, 0.0, 1.5) / 1.5
	var air := lerpf(-49.0, -27.0, gust) - (18.0 if indoors else 0.0)
	_wind.volume_db = lerpf(_wind.volume_db, -80.0 if wet else air, fade)
	var leaves := lerpf(-57.0, -32.0, gust)
	_leaves.volume_db = lerpf(_leaves.volume_db, -80.0 if wet or indoors else leaves, fade)
	if _wind.stream_paused != wet:
		_wind.stream_paused = wet
		_leaves.stream_paused = wet


## Quiet music for where you are. Fades slowly from one to the next.
func music(tune: String, delta: float) -> void:
	var level := -13.0
	for t: String in _tunes:
		_tunes[t].volume_db = move_toward(_tunes[t].volume_db, level if t == tune else -60.0, delta * (9.0 if t != tune else 14.0))
