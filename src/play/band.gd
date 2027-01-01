class_name Band
extends Node3D
## Who plays which instrument, and what everybody hears and sees of it. One says to the host "I
## play" and the host puts them into the song that is on nearby. Where in that song everybody is
## comes from the shared world time, so two paws on two computers stay on one beat, and somebody
## who joins halfway comes in at the right bar.

const JOIN := 17.0                 # closer than this you play the same song
const HEARD := 30.0                # as far as you hear it
const VOICES := 8                  # parts sounding at once; more than eight sound like eight
const PICKS := 10                  # and notes picked by hand
const LOUD := -4.0
const OFF := 0.09                  # seconds out of step before a part is set right
const EASE := 4.0                  # how fast an instrument comes up and goes down
const NONE := -1
const TICK := 0.5


## One who plays: a player by their number, or somebody who lives here by a number below zero.
class Player_ extends RefCounted:
	var key := 0
	var item := ""
	var song := 0
	var since := 0.0
	var note := NONE               # NONE follows the song, else the note picked by hand
	var began := 0.0
	var body: Critter              # of somebody who lives here
	var step := -1
	var last_note := NONE


var play: Play
var on := {}                       # key -> Player_
var near := false                  # music close to our own ears: the world's own waits
var heard: Player_                 # the nearest of them
var song := 0                      # ours, for when we begin
var asked := false                 # we hold the button
var note := NONE
var _sent := [false, 0, NONE]
var _wait := 0.0
var _tick := 0.0
var _now := 0.0                    # the world's time without the small jumps it makes over the net
var _voices: Array = []            # [AudioStreamPlayer3D, key, file, how loud 0..1]
var _picks: Array[AudioStreamPlayer3D] = []
var _next := 0
var _when := {}                    # host: peer -> when they last asked something
var _eased := {}                   # key -> [up, going]
var _shown := {}                   # critter -> instrument node
var _own: MeshInstance3D
var _notes := MultiMeshInstance3D.new()
var _said := [NONE, 0.0]
var _named := [NONE, 0.0, -99.0]


func _ready() -> void:
	name = "Band"
	Net.ended.connect(func(_why: String) -> void: _clear())
	Net.roster_changed.connect(_forget_gone)
	if Net.dedicated:
		return
	for i in VOICES:
		_voices.append([_voice(), 0, "", 0.0])
	for i in PICKS:
		_picks.append(_voice())
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = PlayLooks.note()
	many.instance_count = VOICES * 3
	many.visible_instance_count = 0
	_notes.multimesh = many
	_notes.material_override = Critter.felt()
	_notes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_notes.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 600, 8000))
	add_child(_notes)


func _voice() -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.bus = "Music"
	v.unit_size = 5.0
	v.max_distance = HEARD + 6.0
	v.max_db = -3.0                          # right beside four of them it still isn't too loud
	v.attenuation_filter_cutoff_hz = 9000.0
	add_child(v)
	return v


func _clear() -> void:
	on.clear()
	_when.clear()
	_eased.clear()
	asked = false
	_sent = [false, 0, NONE]
	near = false
	heard = null
	for v: Array in _voices:
		v[0].stop()
		v[1] = 0
		v[3] = 0.0
	for c: Variant in _shown.keys():
		if is_instance_valid(_shown[c]):
			_shown[c].queue_free()
	_shown.clear()


func _forget_gone() -> void:
	for key: int in on.keys():
		if key > 0 and not Net.roster.has(key):
			on.erase(key)
			_eased.erase(key)


# ------------------------------------------------------------------ where they are

func where(it: Player_) -> Vector3:
	if it.key > 0:
		var p: Player = play.world.players.get(it.key)
		return p.global_position if p != null else Vector3.INF
	if Jukebox.is_key(it.key):
		return Jukebox.spots.get(it.key, Vector3.INF)
	return play.pastimes.where(it.key)


## Where in the song somebody is, in seconds.
func place(it: Player_) -> float:
	return fposmod(_now - it.since, Tunes.length(it.song))


## The one we hear at some place, or null.
func music_at(at: Vector3, reach: float) -> Player_:
	var best: Player_ = null
	var least := reach
	for it: Player_ in on.values():
		var far := where(it).distance_to(at)
		if far < least:
			least = far
			best = it
	return best


## A slow song close by, for two who want to dance.
func slow_near(at: Vector3, reach: float) -> bool:
	for it: Player_ in on.values():
		if Tunes.SONGS[it.song].feel == "slow" and where(it).distance_to(at) < reach:
			return true
	return false


func playing(key: int) -> bool:
	return on.has(key)


# ------------------------------------------------------------------ our own paws

static func holds(p: Player) -> bool:
	return not item_of(p).is_empty()


## What somebody could play right now: the thing in their paw, or the piano they sit at.
static func item_of(p: Player) -> String:
	if at_piano(p):
		return PlayThings.PIANO
	return p.held_item if p.held == "item" and PlayThings.plays(p.held_item) and p.held_item != PlayThings.PIANO else ""


static func at_piano(p: Player) -> bool:
	if not p.sitting:
		return false
	var seat: Base.Piece = p.world.base.pieces.get(p.world.together.snug.row_of(p.id))
	return seat != null and seat.kind == PlayThings.PIANO


## The piano this one sits at, or null.
func piano_of(key: int) -> Base.Piece:
	return play.world.base.pieces.get(play.world.together.snug.row_of(key)) if key > 0 else null


## Room for both paws: not swimming, not at the helm, not under the glass of a small ship.
func why_not(p: Player) -> String:
	if p.swimming or p.asleep or p.frozen or p.riding != null or p.companion != null and p.companion.mounted:
		return "Not in here"
	var ship := p.boat()
	if ship != null and not ship.has_deck() and ship is not LittleRide:
		return "It's too snug for music in here"
	if ship != null and ship.crew[0] == p.id and not p.deck.up and ship.berth == Ship.Berth.FREE:
		return "Both paws are at the helm"
	return ""


## Hands asks before anything else gets the click. True while we play.
func hands(h: Hands, delta: float) -> bool:
	var p := h.player
	_wait -= delta
	if not holds(p) or play.busy(p):
		_quiet()
		return false
	if Controls.tapped("pick_piece") or Controls.tapped("turn"):
		next_song()
		return true
	var was := asked
	if Settings.now.reel_tap:
		if Controls.tapped("reel"):
			asked = not asked
	else:
		asked = Controls.held("reel")
	if asked and not was:
		var why := why_not(p)
		if why:
			asked = false
			if Controls.tapped("reel"):
				p.angler.message.emit(why)
	elif asked and why_not(p):
		asked = false
	if not asked:
		_tell()
		return false
	note = Tunes.aimed(p.pitch) if Controls.held("sprint") else NONE
	_tell()
	var mine: Player_ = on.get(p.id)
	# Its name for a moment, then nothing stands in front of the music.
	if mine == null or mine.song != _named[0] or mine.since != _named[1]:
		_named = [song if mine == null else mine.song, 0.0 if mine == null else mine.since, Clock.now]
	if Clock.now - float(_named[2]) < 4.0:
		h.prompt = "“%s”" % Tunes.SONGS[_named[0]].name
	h.keys = keys(p)
	return true


func keys(p: Player) -> String:
	if not holds(p):
		return ""
	if asked:
		return "Look up and down for the notes" if note != NONE else "RMB  Next song    Hold Shift  Pick the notes"
	return ("Hold LMB  Play" if not Settings.now.reel_tap else "LMB  Play") + "    RMB  Next song"


func _quiet() -> void:
	if asked or _sent[0]:
		asked = false
		note = NONE
		_tell()


## The host hears of it only when something changed.
func _tell() -> void:
	var now := [asked, song, note]
	if now == _sent or not Net.active or asked and _sent[0] and _wait > 0.0:
		return
	_wait = 0.09
	_sent = now
	var me := play.world.me
	_ask_play.rpc_id(1, item_of(me) if asked and me != null else "", song, note)


func next_song() -> void:
	var me := play.world.me
	var mine: Player_ = on.get(me.id) if me != null else null
	song = ((mine.song if mine != null else song) + 1) % Tunes.SONGS.size()
	Save.play_book["song"] = song
	Save.touch()
	_sent[1] = song
	Sfx.play("click", -12.0, 1.2)
	if mine != null:
		_ask_song.rpc_id(1, song)
	else:
		me.angler.message.emit("“%s”" % Tunes.SONGS[song].name)


# ------------------------------------------------------------------ the host

@rpc("any_peer", "reliable", "call_local")
func _ask_play(item: String, wish: int, picked: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = play.world.players.get(peer)
	if item.is_empty():
		if on.has(peer):
			_stops.rpc(peer)
		return
	if p == null or not PlayThings.plays(item) or not Tunes.known(wish) or picked < NONE or picked >= Tunes.NOTES:
		return
	if Clock.now < float(_when.get(peer, -9.0)) + 0.05 and Clock.now >= float(_when.get(peer, -9.0)):
		return
	_when[peer] = Clock.now
	if p.asleep or p.frozen or p.swimming:
		return
	var mine: Player_ = on.get(peer)
	if mine != null and mine.item == item:
		_plays.rpc(peer, item, mine.song, mine.since, picked)
		return
	var with := _company(peer)
	if with != null:
		_plays.rpc(peer, item, with.song, with.since, picked)
	else:
		_plays.rpc(peer, item, wish, Tunes.start(wish, Clock.now), picked)


## The nearest one whose song is on already.
func _company(key: int) -> Player_:
	var mine: Vector3 = where(on[key]) if on.has(key) else play.world.players[key].global_position
	var best: Player_ = null
	var least := JOIN
	for it: Player_ in on.values():
		var far := where(it).distance_to(mine)
		if it.key != key and far < least:
			least = far
			best = it
	return best


## Everybody who is in one song with this one, themselves too.
func _together(it: Player_) -> Array:
	return on.values().filter(func(o: Player_) -> bool: return o.song == it.song and o.since == it.since and where(o).distance_to(where(it)) < JOIN * 1.5)


@rpc("any_peer", "reliable", "call_local")
func _ask_song(wish: int) -> void:
	if not multiplayer.is_server() or not Net.active or not Tunes.known(wish):
		return
	var it: Player_ = on.get(Net.sender())
	if it == null or Clock.now < float(_when.get(-it.key, -9.0)) + 0.25 and Clock.now >= float(_when.get(-it.key, -9.0)):
		return
	_when[-it.key] = Clock.now
	var since := Tunes.start(wish, Clock.now + 0.12)
	for other: Player_ in _together(it):
		_plays.rpc(other.key, other.item, wish, since, other.note)


## Two songs that have come close to each other become one, the older of them.
func _merge() -> void:
	for it: Player_ in on.values():
		var with := _company(it.key)
		if with != null and (with.song != it.song or with.since != it.since) and (with.began < it.began or with.began == it.began and with.key < it.key):
			_plays.rpc(it.key, it.item, with.song, with.since, it.note)
			return


## Somebody who lives here takes up an instrument, by the world's time: the same on every computer.
func neighbour(key: int, item: String, song_: int, since: float, body: Critter) -> void:
	var it: Player_ = on.get(key)
	if it == null:
		it = Player_.new()
		it.key = key
		it.item = item
		it.song = song_
		it.since = since
		it.began = Clock.now
		on[key] = it
	it.body = body


func neighbour_stops(key: int) -> void:
	if on.has(key):
		on.erase(key)


func send_to(peer: int) -> void:
	for it: Player_ in on.values():
		_plays.rpc_id(peer, it.key, it.item, it.song, it.since, it.note)


# ------------------------------------------------------------------ everybody hears

@rpc("authority", "reliable", "call_local")
func _plays(key: int, item: String, song_: int, since: float, picked: int) -> void:
	var it: Player_ = on.get(key)
	if it == null:
		if key < 0:
			play.pastimes.wish(key, song_, since)
			return
		it = Player_.new()
		it.key = key
		it.began = Clock.now
		on[key] = it
	it.item = item
	it.song = song_
	it.since = since
	it.note = picked
	if key == Net.my_id():
		if song != song_:
			song = song_
			_sent[1] = song
		Save.tally_up("played_music", 1 if Clock.now - it.began < 0.01 else 0)


@rpc("authority", "reliable", "call_local")
func _stops(key: int) -> void:
	on.erase(key)


# ------------------------------------------------------------------ sound

func _physics_process(delta: float) -> void:
	if not Net.active:
		return
	# The host says the time every few seconds, and that can be a little off each time. A song
	# mustn't stumble over that, so ours only leans towards it.
	_now += delta
	var off := Clock.now - _now
	_now = Clock.now if absf(off) > 0.25 else _now + off * minf(1.0, delta * 0.4)
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK
		if multiplayer.is_server():
			_check()
			_merge()
		if not Net.dedicated:
			_hush_boxes()
	if Net.dedicated or _voices.is_empty():
		return
	var ear := get_viewport().get_camera_3d()
	if ear == null:
		return
	_listen(ear.global_position, delta)
	_pick_notes(ear.global_position)


## Host: nobody plays on who swims, sleeps, or put it away.
func _check() -> void:
	for it: Player_ in on.values():
		if it.key < 0:
			continue
		var p: Player = play.world.players.get(it.key)
		if p == null or p.asleep or p.frozen or p.swimming or Clock.now - it.began > 1.5 and item_of(p) != it.item:
			_stops.rpc(it.key)


func _listen(ear: Vector3, delta: float) -> void:
	heard = music_at(ear, HEARD)
	near = heard != null and where(heard).distance_to(ear) < HEARD * 0.8
	_say(ear)
	# Only the band closest by. One further off would only be noise under it.
	var want: Array = []
	if heard != null:
		for it: Player_ in on.values():
			if it.song == heard.song and it.since == heard.since and it.note == NONE and where(it).distance_to(ear) < HEARD:
				want.append(it)
		want.sort_custom(func(a: Player_, b: Player_) -> bool: return where(a).distance_squared_to(ear) < where(b).distance_squared_to(ear))
		want = want.slice(0, VOICES)
	var file_of := func(it: Player_) -> String: return "%s_%s" % [Tunes.SONGS[it.song].id, PlayThings.SOUNDS[it.item]]
	var same := {}
	for it: Player_ in want:
		same[it.item] = int(same.get(it.item, 0)) + 1
	var fresh: Array = []
	for v: Array in _voices:
		var it: Player_ = on.get(v[1]) if v[1] != 0 else null
		var stays: bool = it != null and it in want and file_of.call(it) == v[2] and v[0].get_meta("since", -1.0) == it.since
		v[3] = move_toward(v[3], 1.0 if stays and not play.world.great.showing() else 0.0, delta * (7.0 if stays else 9.0))
		if stays:
			want.erase(it)
			_set_voice(v, it, ear, same[it.item])
		elif v[1] != 0:
			_volume(v, ear, 1)
			if v[3] <= 0.0:
				v[0].stop()
				v[1] = 0
		if v[1] == 0:
			fresh.append(v)
	for it: Player_ in want:
		if fresh.is_empty():
			break
		var v: Array = fresh.pop_back()
		v[1] = it.key
		v[2] = file_of.call(it)
		v[3] = 0.15
		v[0].stream = Tunes.part(it.song, PlayThings.SOUNDS[it.item])
		v[0].set_meta("since", it.since)
		_set_voice(v, it, ear, same[it.item])
		v[0].play(_lead(it, v))
	_keep_step()


## A music box close by waits while somebody plays: two tunes at once are none.
func _hush_boxes() -> void:
	for p: Base.Piece in play.world.base.power._sounds.values():
		var box: AudioStreamPlayer3D = p.parts.get("spark_music") if p.kind == "music_box" else null
		if box != null:
			box.unit_size = 0.04 if near else 2.5


## Where a part starts so that it runs in step with the ones already sounding.
func _lead(it: Player_, fresh: Array) -> float:
	for v: Array in _voices:
		if v != fresh and v[0].playing and v[0].has_stream_playback() and v[0].get_meta("since", -1.0) == it.since and v[2].begins_with(str(Tunes.SONGS[it.song].id)) and v[3] > 0.2:
			return fposmod(v[0].get_playback_position(), Tunes.length(it.song))
	return place(it)


## A part that has drifted from the world's time is set right, all of them in the same moment.
func _keep_step() -> void:
	if posmod(Engine.get_physics_frames(), 20) != 0:
		return
	var late := false
	for v: Array in _voices:
		var it: Player_ = on.get(v[1]) if v[1] != 0 else null
		if it == null or not v[0].playing or v[0].get_meta("since", -1.0) != it.since:
			continue
		var long := Tunes.length(it.song)
		var gap := absf(v[0].get_playback_position() + AudioServer.get_time_since_last_mix() - place(it))
		if minf(gap, long - gap) > OFF:
			late = true
	if not late:
		return
	for v: Array in _voices:
		var it: Player_ = on.get(v[1]) if v[1] != 0 else null
		if it != null and v[0].playing and v[0].get_meta("since", -1.0) == it.since:
			v[0].play(place(it))


func _set_voice(v: Array, it: Player_, ear: Vector3, others: int) -> void:
	v[0].global_position = where(it) + Vector3.UP * 0.8
	_volume(v, ear, others)


## Two flutes on one tune aren't twice as loud. From the other side of the water it's only a hum.
func _volume(v: Array, ear: Vector3, others: int) -> void:
	var at: Vector3 = v[0].global_position
	var base := play.world.base
	var through := base.is_wet(at) != base.is_wet(ear) or CocoHull.ship_of(at) != CocoHull.ship_of(ear)
	v[0].unit_size = 1.7 if through else 5.0
	v[0].attenuation_filter_cutoff_hz = 700.0 if through else 9000.0
	v[0].volume_db = LOUD - (7.0 if through else 0.0) - 14.0 * log(maxf(1.0, others)) / log(10.0) + linear_to_db(maxf(0.0001, v[3] * v[3]))


## Notes picked by hand: at once when you look for another one, and again on every beat.
func _pick_notes(ear: Vector3) -> void:
	for it: Player_ in on.values():
		if it.note == NONE:
			it.last_note = NONE
			continue
		var far := where(it).distance_to(ear)
		if far > HEARD:
			continue
		var kind: String = PlayThings.SOUNDS[it.item]
		var beat := float(Tunes.SONGS[it.song].beat)
		var grid := beat * (3.0 if kind in ["flute", "guitar"] and beat < 0.5 and int(Tunes.SONGS[it.song].step) == 3 else 1.0)
		var part := (_now - it.since) / grid
		var step := floori(part)
		var changed := it.note != it.last_note
		if not changed and step == it.step:
			continue
		it.step = step + (1 if changed and part - step > 0.72 else 0)         # so close before the beat it is the beat
		it.last_note = it.note
		var what := Tunes.single(it.song, kind, it.note)
		var v := _picks[_next]
		_next = (_next + 1) % _picks.size()
		v.stream = Tunes.stream(what[0])
		v.pitch_scale = what[1]
		v.global_position = where(it) + Vector3.UP * 0.8
		v.volume_db = LOUD - (1.0 if not play.world.great.showing() else 90.0)
		v.play()
		it.set_meta("picked", _now)


## What somebody with captions on reads.
func _say(ear: Vector3) -> void:
	var now := heard.song if heard != null and where(heard).distance_to(ear) < HEARD * 0.7 else NONE
	if now == _said[0]:
		return
	_said[0] = now
	if now == NONE or not Settings.now.captions:
		return
	var kinds := PackedStringArray()
	for it: Player_ in on.values():
		if Jukebox.is_key(it.key):
			if it.song == now and not kinds.has("a jukebox"):
				kinds.append("a jukebox")
			continue
		var word: String = {"guitar": "a guitar", "flute": "a flute", "drum": "a drum", "rattle": "a rattle", "piano": "a piano"}[PlayThings.SOUNDS[it.item]]
		if it.song == now and not kinds.has(word):
			kinds.append(word)
	Sfx.captioned.emit("%s: “%s”" % [" and ".join([", ".join(kinds.slice(0, -1)), kinds[-1]].filter(func(t: String) -> bool: return not t.is_empty())), Tunes.SONGS[now].name])


# ------------------------------------------------------------------ what everybody sees

## Called for everyone who might hold one, after the critters have moved themselves.
func pose(delta: float) -> void:
	for p: Player in play.world.players.values():
		_pose_player(p, delta)
	for it: Player_ in on.values():
		if it.key < 0 and is_instance_valid(it.body) and it.body.is_visible_in_tree():
			_hold(it.key, it.body, it.item, it, delta, true, false, it.body.pace > 0.2)
	for c: Variant in _shown.keys():
		if not is_instance_valid(c):
			_shown.erase(c)
		elif not c.has_meta("music") or int(c.get_meta("music")) != Engine.get_process_frames():
			_put_away(c)
	_float_notes()


func _pose_player(p: Player, delta: float) -> void:
	var item := item_of(p) if holds(p) and not play.busy(p) and why_not(p).is_empty() else ""
	var it: Player_ = on.get(p.id)
	if p.local:
		_own_view(p, item, it, delta)
	if item.is_empty():
		return
	var c: Critter = p._shadow if p.local else p._critter
	if not c.visible:
		return
	_hold(p.id, c, item, it, delta if not p.local else 0.0, play.world.together.gestures.kind_of(p.id) == Gestures.NONE, p.local, p.velocity.length() > 0.4 if p.local else c.pace > 0.4)


## `left` says whether the left paw is ours to use: it may be waving.
func _hold(key: int, c: Critter, item: String, it: Player_, delta: float, left: bool, shadow: bool, moves: bool) -> void:
	var state: Array = _eased.get_or_add(key, [0.0, 0.0])
	if delta > 0.0:
		state[0] = move_toward(state[0], 1.0 if it != null or item != PlayThings.FLUTE and item != PlayThings.RATTLE else 0.0, delta * EASE)
		state[1] = move_toward(state[1], 1.0 if it != null else 0.0, delta * EASE)
	var up := smoothstep(0.0, 1.0, state[0])
	var going := smoothstep(0.0, 1.0, state[1])
	var node: MeshInstance3D = _shown.get(c) if is_instance_valid(_shown.get(c)) else null
	if node == null or node.get_meta("item", "") != item:
		if node != null:
			node.queue_free()
		node = _instrument(item, shadow)
		c.add_child(node)
		_shown[c] = node
	node.show()
	c.set_meta("music", Engine.get_process_frames())
	if item == PlayThings.PIANO and piano_of(key) != null:
		node.global_transform = piano_of(key).node.global_transform
	var song_ := it.song if it != null else song
	var t := place(it) if it != null else 0.0
	if going > 0.0:
		PlayPose.groove(c, song_, t, going, item, moves, c.head.rotation.x if key > 0 and not shadow else 0.0)
	PlayPose.hold(c, node, item, up, going, song_, t, it.note if it != null else NONE, not left)


func _instrument(item: String, shadow: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = PlayLooks.instrument(item) if item != PlayThings.PIANO else null
	node.material_override = Critter.felt()
	node.set_meta("item", item)
	if item == PlayThings.DRUM:
		var strap := MeshInstance3D.new()
		strap.name = "Strap"
		strap.material_override = Critter.felt()
		node.add_child(strap)
	if shadow:
		for mi: MeshInstance3D in [node] + node.get_children():
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	else:
		Settings.draw_until(node, 60.0)
	return node


func _put_away(c: Critter) -> void:
	if is_instance_valid(_shown[c]):
		_shown[c].queue_free()
	_shown.erase(c)
	PlayPose.let_go(c)


## The instrument in our own view.
func _own_view(p: Player, item: String, it: Player_, delta: float) -> void:
	var state: Array = _eased.get_or_add(p.id, [0.0, 0.0])
	if item.is_empty() or Controls.clean:
		if _own != null:
			_own.hide()
		state[0] = 0.0
		return
	state[0] = move_toward(state[0], 1.0 if it != null or item != PlayThings.FLUTE else 0.0, delta * EASE)
	state[1] = move_toward(state[1], 1.0 if it != null else 0.0, delta * EASE)
	if _own == null or not is_instance_valid(_own):
		_own = MeshInstance3D.new()
		_own.layers = RodModel.HELD_LAYER
		_own.material_override = Critter.felt()
		_own.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p._grip.add_child(_own)
	if _own.get_meta("item", "") != item:
		_own.set_meta("item", item)
		_own.mesh = PlayLooks.instrument(item) if item != PlayThings.PIANO else null
	_own.show()
	if item == PlayThings.PIANO and piano_of(p.id) != null:
		_own.global_transform = piano_of(p.id).node.global_transform
		return
	_own.transform = PlayPose.own(item, smoothstep(0.0, 1.0, state[0]), smoothstep(0.0, 1.0, state[1]), it.song if it != null else song, place(it) if it != null else 0.0, it.note if it != null else NONE)


func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	if _own == null or not is_instance_valid(_own) or not _own.visible:
		return
	var it: Player_ = on.get(who.id)
	var state: Array = _eased.get(who.id, [0.0, 0.0])
	PlayPose.own_paws(_own.get_meta("item"), _own.transform, state[0], state[1], it.song if it != null else song, place(it) if it != null else 0.0, it.note if it != null else NONE, want, sure)


## Little notes that float up from whoever plays. One picked by hand flies as high as it sounds.
func _float_notes() -> void:
	var many := _notes.multimesh
	var cam := get_viewport().get_camera_3d()
	var n := 0
	if cam != null and heard != null:
		var face := cam.global_basis
		for it: Player_ in on.values():
			if n >= many.instance_count or where(it).distance_to(cam.global_position) > 26.0 or it.key == Net.my_id() and it.note == NONE:
				continue
			var from := where(it) + Vector3.UP * 1.05
			var every := Tunes.tap(it.song) * (2.0 if Tunes.tap(it.song) < 1.0 else 1.0)
			for i in 3:
				var life := every * 3.0
				var t := fposmod(_now - it.since + i * every, life) / life
				var which := floori((_now - it.since + i * every) / life) * 3 + i + absi(it.key)
				var side := sin(which * 2.4) * 0.34
				var high := 0.42 * float(it.note) / Tunes.NOTES if it.note != NONE else 0.10 * (which % 3)
				var big := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.66, 1.0, t)) * 1.15
				var at := from + face.x * (side + 0.09 * sin(t * 7.0 + which)) + Vector3.UP * (0.18 + high + 0.85 * t)
				if it.key == Net.my_id():
					at = cam.global_position - face.z * 1.25 + face.x * (side * 0.9 + 0.05 * sin(t * 7.0)) + face.y * (-0.34 + high * 0.8 + 0.42 * t)
				else:
					big *= smoothstep(0.9, 2.2, at.distance_to(cam.global_position))        # none as big as a head right before our eyes
				many.set_instance_transform(n, Transform3D(face * Basis(Vector3.BACK, 0.3 * sin(t * 5.0 + which)).scaled(Vector3.ONE * maxf(big, 0.001)), at))
				many.set_instance_color(n, [PlayLooks.CORAL, Color("ffd25e"), PlayLooks.TEAL.lightened(0.2), Color("b79be0")][which % 4])
				n += 1
	many.visible_instance_count = n
