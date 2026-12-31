extends Bot
## tools/test.sh play: music with instruments, kites and skipping stones. Alone, or with --coop a
## host, a guest who tries tricks and leaves and comes back.

const PORT := 24981
const PIER := Vector3(0.0, 1.35, -50.0)
const SAND := Vector3(9.4, 0, -27.0)

var play: Play
var b: Base
var sync := ""
var noted: Array[String] = []
var said: Array[String] = []


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	play = world.play
	b = world.base
	world.together.noted.connect(func(line: String) -> void: noted.append(line))
	Sfx.captioned.connect(func(line: String) -> void: said.append(line))
	match role:
		"host": await _host()
		"guest": await _guest()
		_: await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _mark(name_: String) -> void:
	FileAccess.open(sync.path_join(name_), FileAccess.WRITE).store_8(1)


func _until_mark(name_: String, seconds := 25.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(name_)), seconds)


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Controls.set_menu_open(false)


func _pack(items: Dictionary) -> void:
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.hot = 0
	Save.give(items)
	me().pick(0)


func _put(kind: String, at: Vector3, yaw := 0.0, data := {}) -> Base.Piece:
	var id := b._next_id
	b._add.rpc(id, kind, Vector3i.ZERO, 0, at, yaw, data, false)
	return b.pieces[id]


func _clear() -> void:
	for id: int in b.pieces.keys():
		b._remove.rpc(id)


func _sand(at := SAND) -> Vector3:
	return Vector3(at.x, world.terrain.height(at.x, at.z) + 0.05, at.z)


# ------------------------------------------------------------------ alone

func _solo() -> void:
	Save.player_name = "Clover"
	Net.play_solo()
	await wait(0.4)
	_calm()
	world.neighbours.set_process(false)
	open_test_ideas()
	Clock.now = Clock.DAY * 0.30
	me().teleport(PIER)
	await wait(0.3)
	_things()
	_songs()
	_round_and_round()
	await _music()
	await _notes()
	await _ways_to_hold()
	await _listeners()
	await _thanks()
	await _wind()
	await _kite()
	await _tie()
	await _ship_kite()
	await _hops()
	await _throwing()
	await _best()
	await _pastimes()
	await _speed()
	await _again()


func _things() -> void:
	for id: String in PlayThings.ITEMS:
		var recipe: Array = Items.RECIPES.filter(func(r: Dictionary) -> bool: return r.gives == id)
		check(Items.LIST.has(id) and Hotbar.fits(id) and recipe.size() == 1 and recipe[0].at in ["hand", "workbench"], "%s can be made and held" % Items.name_of(id))
		var box := Items.mesh_of(id).get_aabb()
		check(box.size.length() > 0.3 and box.size.length() < 4.0, "and has a shape of its own: %.2f" % box.size.length())
		check(str(Items.LIST[id].about).length() < 90, "its line fits: %d letters" % str(Items.LIST[id].about).length())
	var first: Dictionary = Items.RECIPES.filter(func(r: Dictionary) -> bool: return r.gives == PlayThings.FLUTE)[0]
	check(first.at == "hand" and first.cost == {"fibre": 3}, "the first one costs next to nothing")
	check(PackOrder.kind_of(PlayThings.DRUM) == PackOrder.TOOLS and PackOrder.kind_of(PlayThings.KITE) == PackOrder.TOOLS, "they lie with the tools when the pack is tidied")
	check(PlayThings.tidy({"song": 99, "shape": "x", "colour": -4}) == {"song": 99 % Tunes.SONGS.size(), "shape": 0, "colour": 0} and PlayThings.tidy(null).size() == 3, "a strange save is put right")


func _songs() -> void:
	for n in Tunes.SONGS.size():
		var sizes := {}
		for kind: String in Tunes.KINDS:
			var part := Tunes.part(n, kind)
			sizes[snappedf(part.get_length(), 0.0001)] = true
			check(part.loop, "%s for %s goes round" % [Tunes.SONGS[n].name, kind])
		check(sizes.size() == 1 and absf(sizes.keys()[0] - Tunes.length(n)) < 0.001, "%s: four parts of the same %.3f s, as long as its beats" % [Tunes.SONGS[n].name, Tunes.length(n)])
	check(absf(sin(Tunes.start(Tunes.SLOW, 123.4) * PI / Sweet.BEAT)) < 0.001 and is_equal_approx(Tunes.tap(Tunes.SLOW), Sweet.BEAT), "the slow one begins with a sway of the slow dance")
	var fine := true
	for n in Tunes.SONGS.size():
		for kind: String in ["guitar", "flute"]:
			var last := 0
			for i in Tunes.NOTES:
				var m := Tunes.midi(n, kind, i)
				var what := Tunes.single(n, kind, i)
				fine = fine and m > last and float(what[1]) > 0.78 and float(what[1]) < 1.27 and posmod(m - int(Tunes.SONGS[n].root), 12) in Tunes.NICE
				last = m
	check(fine, "notes to pick climb, stay in the key and are never bent far")
	check(Tunes.aimed(-1.2) == 0 and Tunes.aimed(1.2) == Tunes.NOTES - 1 and Tunes.aimed(-0.03) in [4, 5], "looking down and up picks them")


## What the game itself mixes: over the end of a song and on from its beginning, without a gap or a
## click, and four parts together stay under the top.
func _round_and_round() -> void:
	var worst := 0.0
	var gap := 0.0
	var top := 0.0
	var name_ := ""
	for n in Tunes.SONGS.size():
		var sum := PackedFloat32Array()
		for kind: String in Tunes.KINDS:
			var part := Tunes.part(n, kind)
			var over: AudioStreamPlayback = part.instantiate_playback()
			over.start(part.get_length() - 0.25)
			var a := over.mix_audio(1.0, 24000)
			var fresh: AudioStreamPlayback = part.instantiate_playback()
			fresh.start(0.0)
			var c := fresh.mix_audio(1.0, 12000)
			if a.size() < 24000 or c.size() < 12000:
				check(false, "%s %s is mixed" % [Tunes.SONGS[n].id, kind])
				continue
			# Find where the beginning lies in what was mixed over the end.
			var best := INF
			var at := 0
			var loud := 0.0001
			for i in range(0, 6000, 7):
				loud += absf(c[i].x)
			for shift in range(10000, 14000):
				var off := 0.0
				for i in range(0, 700, 35):
					off += absf(a[shift + i].x - c[i].x)
				if off < best:
					best = off
					at = shift
			var differs := 0.0
			for i in range(0, 6000, 7):
				differs += absf(a[at + i].x - c[i].x)
			if differs / loud > gap:
				gap = differs / loud
				name_ = "%s %s" % [Tunes.SONGS[n].id, kind]
			var seam := 0.0
			var usual := 0.02
			for i in range(1, a.size()):
				var step := absf(a[i].x - a[i - 1].x)
				if absi(i - at) < 60:
					seam = maxf(seam, step)
				else:
					usual = maxf(usual, step)
			worst = maxf(worst, seam / usual)
			sum.resize(a.size())
			for i in a.size():
				sum[i] += a[i].x
		for v in sum:
			top = maxf(top, absf(v))
	check(gap < 0.12, "after its end every song goes on like its beginning: %.3f off at most, %s" % [gap, name_])
	check(worst < 1.3, "no click where it goes round: the step there is %.2f of the biggest elsewhere" % worst)
	var loudest := top * db_to_linear(play.band._voices[0][0].max_db)
	check(top < 1.0 and loudest < 0.8, "four parts together reach %.2f there, %.2f right beside them" % [top, loudest])


func _hold_down(item: String) -> void:
	_pack({item: 1})
	me().hold_item(item)
	await wait(0.15)


func _music() -> void:
	play.band.song = 0
	await _hold_down(PlayThings.GUITAR)
	check(me().hands.keys.contains("Play") and me().hands.keys.contains("Next song"), "it says what the keys do: %s" % me().hands.keys)
	Settings.now.captions = true
	press("reel")
	await wait(0.6)
	var it: Band.Player_ = play.band.on.get(me().id)
	check(it != null and it.item == PlayThings.GUITAR and it.song == 0, "holding the left mouse plays")
	check(me().hands.prompt == "“First light”", "and says what: %s" % me().hands.prompt)
	check(play.band.near and play.band.heard == it, "we hear it, and the world's own music waits")
	var sounding := play.band._voices.filter(func(v: Array) -> bool: return v[0].playing)
	check(sounding.size() == 1 and sounding[0][0].bus == "Music" and sounding[0][2] == "morning_guitar", "one part sounds, as loud as the music setting says")
	check(said.any(func(l: String) -> bool: return l.contains("a guitar") and l.contains("First light")), "captions tell it: %s" % [said])
	Settings.now.captions = false
	var since := it.since
	await tap("pick_piece")
	await wait(0.2)
	check(play.band.on[me().id].song == 1 and play.band.on[me().id].since > since and int(Save.play_book.song) == 1, "the right mouse takes the next song")
	await tap("turn")
	await wait(0.2)
	check(play.band.on[me().id].song == 2, "and so does R")
	check(world.together.sweet.music_near(me().global_position), "the slow song is music to dance to")
	await tap("turn")
	await wait(0.2)
	check(not world.together.sweet.music_near(me().global_position), "a merry one isn't for a slow dance")
	press("reel", false)
	await wait(0.3)
	check(not play.band.on.has(me().id), "letting go stops")
	Settings.now.reel_tap = true
	await tap("reel")
	await wait(0.3)
	check(play.band.on.has(me().id), "with tap instead of hold one press starts it")
	await tap("reel")
	await wait(0.3)
	check(not play.band.on.has(me().id), "and the next one ends it")
	Settings.now.reel_tap = false
	press("reel")
	await wait(0.2)
	me().pick(0)
	await wait(0.4)
	check(not play.band.on.has(me().id), "putting it away ends it too")
	press("reel", false)
	me().angler.cancel()


func _notes() -> void:
	await _hold_down(PlayThings.FLUTE)
	press("reel")
	press("sprint")
	me().pitch = -0.5
	await wait(0.3)
	var it: Band.Player_ = play.band.on.get(me().id)
	check(it != null and it.note == Tunes.aimed(-0.5), "with Shift the look picks a note: %d" % (it.note if it != null else -9))
	me().pitch = 0.4
	await wait(0.3)
	check(play.band.on[me().id].note == Tunes.aimed(0.4), "higher up a higher one: %d" % play.band.on[me().id].note)
	check(play.band._picks.any(func(v: AudioStreamPlayer3D) -> bool: return v.stream != null), "and it sounds")
	press("sprint", false)
	await wait(0.3)
	check(play.band.on[me().id].note == Band.NONE, "without it back into the song")
	press("reel", false)
	me().pitch = 0.0
	await wait(0.3)


func _ways_to_hold() -> void:
	# In the water both paws are for swimming.
	await _hold_down(PlayThings.DRUM)
	me().teleport(Vector3(6.0, -1.2, -58.0))
	await wait(0.5)
	press("reel")
	await wait(0.3)
	check(me().swimming and not play.band.on.has(me().id), "nobody drums while swimming")
	press("reel", false)
	me().teleport(PIER)
	await wait(0.4)
	var seat := _put("bench", Vector3(0.0, 1.3, -47.0))
	me().sit(seat)
	await wait(0.3)
	check(me().sitting and me().hands.keys.contains("Play"), "sitting down it still says how: %s" % me().hands.keys)
	press("reel")
	await wait(0.3)
	check(play.band.on.has(me().id) and me().sitting, "and one plays sitting down")
	press("reel", false)
	await wait(0.2)
	me().stand_up()
	_clear()
	await wait(0.3)
	# Every animal with every instrument: the paws reach it and none of them is pulled out like rubber.
	var worst := 0.0
	var far := 0.0
	var c := Critter.new()
	world.add_child(c)
	c.global_position = PIER + Vector3(0, 0, 4)
	for animal: String in Critter.OWN:
		for body: String in ["slim", "ball"]:
			var look := Wardrobe.of_animal(animal)
			look.body = body
			c.dress(Wardrobe.tidy(look))
			await get_tree().process_frame
			for item: String in PlayThings.SOUNDS.keys().filter(func(id: String) -> bool: return id != PlayThings.PIANO):       # that one nobody holds
				var node := play.band._instrument(item, false)
				c.add_child(node)
				PlayPose.hold(c, node, item, 1.0, 1.0, 0, 3.21, Band.NONE, false)
				for i in 2:
					var paw := c._arms[i].global_transform * (c.fig.hands[i] * 1.06)
					worst = maxf(worst, c._arms[i].basis.get_scale().length() / sqrt(3.0))
					far = maxf(far, paw.distance_to(node.global_position))
				node.queue_free()
	c.queue_free()
	check(worst < 2.0, "arms stretch %.2f times at most, over 13 animals, slim and round" % worst)
	check(far < 0.75, "no paw is further than %.2f m from its instrument" % far)


# ------------------------------------------------------------------ who listens

func _listeners() -> void:
	await _hold_down(PlayThings.FLUTE)
	me().teleport(PIER)
	press("reel")
	await until(func() -> bool: return play.listeners._pool.is_finite(), 3.0)
	var pool := play.listeners._pool
	check(pool.is_finite() and world.terrain.height(pool.x, pool.z) < -1.4 and absf(pool.x) > 1.5, "fish come to the water beside the pier: %s" % pool)
	await wait(4.0)
	check(play.listeners._here > 0.5, "and gather there")
	press("reel", false)
	await wait(0.4)
	# A neighbour comes over and stays while it goes on.
	var village := world.neighbours
	var from := _sand(Vector3(-2.0, 0, -22.0))
	var at := _sand(Vector3(3.5, 0, -16.0))
	village.homes[700] = {"who": "reed", "mat": 0, "at": from, "plan": NeighbourPose.still(from, NeighbourPose.WAIT), "phase": "visit", "day": Clock.day(), "watered": [], "lights": [], "leaving": false, "parcel": "", "layout": village._layout, "welcome": ""}
	village.publish(700)
	me().teleport(at)
	await wait(0.3)
	press("reel")
	await until(func() -> bool: return play.listeners._came.has(700), 12.0)
	var plan: Dictionary = village.homes[700].plan
	var points: PackedVector3Array = plan.points
	check(play.listeners._came.has(700) and points[-1].distance_to(me().global_position) < 4.2, "a neighbour walks over: %.1f m from us at the end" % points[-1].distance_to(me().global_position))
	Clock.now += 12.0
	await wait(1.6)
	var actor: NeighbourActor = village.actors[700]
	actor.show_near(true)
	await wait(1.4)
	check(play.listeners._moved.has(actor.critter), "and dances")
	press("reel", false)
	await wait(1.4)
	check(not play.listeners._moved.has(actor.critter) and absf(actor.critter._body.rotation.y) < 0.01, "until it's over")


func _thanks() -> void:
	# Somebody who lives here stands beside us. However long we play, a few times a day is enough.
	await _hold_down(PlayThings.GUITAR)
	var fan: Vector3 = me().global_position + Vector3(2.0, 0, 0)
	world.neighbours.homes[700].plan = NeighbourPose.still(fan, NeighbourPose.VISIT)
	world.neighbours.homes[700].chat_until = 99999.0
	press("reel")
	await wait(0.3)
	var left := 0
	var money := Save.money
	for round_ in 40:
		for i in 60:
			play.listeners._thank()
		if not play.listeners._lying.is_empty():
			left += 1
			var id: int = play.listeners._lying.keys()[0]
			play.listeners._pick_up.rpc_id(1, id)
			play.listeners._pick_up.rpc_id(1, id)
			await get_tree().process_frame
	press("reel", false)
	var got := (Save.money - money) / Listeners.COINS
	for flower: String in Items.FLOWERS:
		got += Save.count(flower)
	check(left == Listeners.THANKS_A_DAY, "a listener leaves something %d times in a day, no more" % left)
	check(got == left, "and each of them comes to us once: %d" % got)
	world.neighbours._receive(700, {})
	world.neighbours.homes.clear()
	await wait(0.3)


# ------------------------------------------------------------------ kites

func _wind() -> void:
	check(Kites.height_for(0.08) < 0.40 and Kites.height_for(0.45) > 0.85 and Kites.height_for(1.2) < 1.2, "a calm day hangs low (%.2f), a good wind lifts (%.2f)" % [Kites.height_for(0.08), Kites.height_for(0.45)])


func _kite() -> void:
	Clock.now = Clock.DAY * 0.42
	await _hold_down(PlayThings.KITE)
	me().teleport(_sand())
	await wait(0.4)
	check(me().hands.keys.contains("Let it fly") and me().hands.keys.contains("Shape"), "a kite says what the keys do: %s" % me().hands.keys)
	await tap("pick_piece")
	await wait(0.2)
	check(main.hud.panels.kind == "kite", "the right mouse shows shapes and papers")
	main.hud.panels.close()
	Save.play_book["shape"] = 4
	Save.play_book["colour"] = 2
	await wait(0.2)
	await tap("reel")
	await wait(0.4)
	var f: Kites.Flight = play.kites.up.get(me().id)
	check(f != null and f.shape == 4 and f.colour == 2, "the left mouse lets it fly, the one we chose")
	await wait(5.0)
	check(f.at.y - me().global_position.y > 3.0 and f.at.distance_to(f.from) > 8.0, "it climbs: %.1f m up, %.1f m away" % [f.at.y - me().global_position.y, f.at.distance_to(f.from)])
	var hot := Save.hot
	var line := f.line
	Input.action_press("line_up")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("line_up")
	await wait(0.3)
	check(f.line > line and Save.hot == hot, "the wheel lets string out and leaves the hotbar alone: %.1f to %.1f" % [line, f.line])
	var was := f.tug.length()
	me().yaw += 0.7
	await wait(0.25)
	check(f.tug.x > was + 0.1, "a turn of the head makes it swoop: %.2f" % f.tug.x)
	# Under a roof there's no sky for it.
	await tap("take_down")
	await wait(1.4)
	check(not play.kites.up.has(me().id) and play.kites.fading.is_empty() and Save.count(PlayThings.KITE) == 1, "X brings it down and it's still ours")
	me().teleport(Vector3(6.0, -1.2, -58.0))
	await wait(0.4)
	await tap("reel")
	await wait(0.3)
	check(not play.kites.up.has(me().id), "none flies from the water")
	me().teleport(_sand())
	await wait(0.4)


func _fly() -> Kites.Flight:
	await wait(0.45)
	await tap("reel")
	await until(func() -> bool: return play.kites.up.has(me().id), 2.0)
	return play.kites.up.get(me().id)


func _tie() -> void:
	await _hold_down(PlayThings.KITE)
	var at := _sand() + Vector3(0.0, 0, 2.2)
	at.y = world.terrain.height(at.x, at.z)
	var post := _put("flag_post", at)
	me().teleport(_sand())
	await wait(0.4)
	face(at + Vector3.UP * 1.1)
	await _fly()
	await wait(1.2)
	check(me().hands.prompt.contains("Tie the kite to the flag post"), "a post says so: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.5)
	check(play.kites.tied.size() == 1 and not play.kites.up.has(me().id) and Save.count(PlayThings.KITE) == 0, "E ties it there and it keeps flying")
	var f: Kites.Flight = play.kites.tied.values()[0]
	await wait(2.0)
	check(f.at.y > f.from.y + 2.0 and f.from.distance_to(post.pos) < 2.6, "from its knot, %.1f m up" % (f.at.y - f.from.y))
	face(f.from)
	await wait(0.2)
	check(me().hands.prompt.contains("Take your kite back"), "X is for whoever tied it: %s" % me().hands.prompt)
	await tap("take_down")
	await wait(0.4)
	check(play.kites.tied.is_empty() and Save.count(PlayThings.KITE) == 1, "and gives it back")
	# The post goes and the kite comes home.
	me().hold_item(PlayThings.KITE)
	await _fly()
	await wait(0.6)
	face(at + Vector3.UP * 1.1)
	await wait(0.2)
	await tap("interact")
	await wait(0.5)
	check(play.kites.tied.size() == 1, "tied again")
	b._remove.rpc(post.id)
	await wait(1.6)
	check(play.kites.tied.is_empty() and Save.count(PlayThings.KITE) == 1, "with its post gone it comes home by itself")
	# Tied up under a roof there's no sky: it hangs by its string, and flies again when the roof goes.
	var c := Vector3i(3, 0, -13)
	b.load_state([[1, "floor", c, 0, Vector3.ZERO, 0.0, {}], [2, "wall", c, 0, Vector3.ZERO, 0.0, {}], [3, "wall", c, 2, Vector3.ZERO, 0.0, {}], [4, "floor", c + Vector3i.UP, 0, Vector3.ZERO, 0.0, {}]])
	await get_tree().physics_frame
	me().teleport(Pieces.center(c) + Vector3(7.0, 0.4, 0))
	play.kites._hang([8, 0, 0, 9.0, Present.my_token(), "Clover", 4, 0, Pieces.center(c) + Vector3(0, 1.0, 0)])
	var under: Kites.Flight = play.kites.tied[8]
	check(await until(func() -> bool: return under.limp >= 1.0 and under.at.y < under.from.y, 9.0), "under a roof it hangs by its string")
	under.piece = 1
	b._remove.rpc(4)
	check(await until(func() -> bool: return under.limp <= 0.0 and under.at.y > under.from.y + 3.0, 9.0), "and with the roof gone it flies: %.1f m up" % (under.at.y - under.from.y))
	play.kites.reset()
	_clear()
	me().teleport(_sand())
	await wait(0.4)
	# What a save says about kites that nobody could have written.
	play.kites.load_state({"tied": [[1, 2, 3], "x", [5, 99, 99, 9.0, "t", "Hazel", 0, 0, Vector3(0, 3, -30)]], "owed": {"a": "b"}})
	check(play.kites.tied.size() == 1 and play.kites.tied[5].shape == KiteLooks.NAMES.size() - 1, "a strange save is read as far as it makes sense")
	play.kites.reset()


func _ship_kite() -> void:
	var ship := world.shipyard._new_ship(77, Vector3(18, 0, -70), 0.4, Ship.ACORN)
	ship.crew[1] = me().id
	world.shipyard.riders[me().id] = ship
	await wait(0.4)
	me().deck.stand(Vector3(0, ship.deck_height(Vector3(0, 1, 0)), 0.3), ship)
	await _hold_down(PlayThings.KITE)
	await wait(0.3)
	check(me().hands.keys.contains("Let it fly"), "on deck it says how: %s" % me().hands.keys)
	await _fly()
	await wait(1.0)
	check(me().hands.prompt.contains("Tie the kite to Acorn"), "and E is for the stern: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.5)
	check(play.kites.tied.size() == 1 and play.kites.tied.values()[0].ship == 77, "it flies behind the ship")
	var f: Kites.Flight = play.kites.tied.values()[0]
	ship.position += Vector3(5, 0, 3)
	await wait(0.2)
	check(f.from.distance_to(ship.global_transform * Kites.stern(ship)) < 0.6, "and goes where it goes")
	# A ship that dives takes it along and brings it up again.
	f.from.y = -2.0
	play.kites._fly(f, Vector3(18, -2.0, -70), Vector3.ZERO, 0.02)
	play.kites._show(f, 0.02, Vector3(18, 0, -70))
	check(not f.node.visible and f.out < 1.0, "under water it's folded away")
	await wait(3.0)
	check(f.node.visible and f.out > 5.0, "and up here it climbs again")
	await _hold_down(PlayThings.DRUM)
	press("reel")
	await wait(0.4)
	check(play.band.on.has(me().id), "on deck there's room for a drum")
	press("reel", false)
	await wait(0.2)
	me().deck.sit()
	ship.crew[1] = 0
	ship.crew[0] = me().id
	check(play.band.why_not(me()) == "Both paws are at the helm", "but not at the helm")
	ship.crew[0] = 0
	world.shipyard.riders.erase(me().id)
	play.kites.reset()
	world.shipyard.ships.erase(77)
	ship.queue_free()
	me().teleport(_sand())
	await wait(0.4)


# ------------------------------------------------------------------ stones

func _hops() -> void:
	var last := 0
	var climbs := true
	for i in 11:
		var n := Stones.hops_for(i / 10.0, -0.09, 0.0, 0.5)
		climbs = climbs and n >= last
		last = n
	check(climbs and last >= 8, "the better the moment, the more hops: %d at the full ring" % last)
	check(Stones.hops_for(0.95, -0.09, 0.0, 0.5) > Stones.hops_for(0.95, -0.75, 0.0, 0.5) + 3, "and the flatter the look")
	var three := 0
	var seven := 0
	var twelve := 0
	var most := 0
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in 2000:
		# Somebody who tries for the first time, and somebody who has thrown a hundred.
		three += int(Stones.hops_for(dice.randf_range(0.45, 0.95), dice.randf_range(-0.35, -0.05), 0.3, dice.randf()) >= 3)
		var n := Stones.hops_for(dice.randf_range(0.80, 1.0), dice.randf_range(-0.16, -0.05), 0.3, dice.randf())
		seven += int(n >= 7)
		twelve += int(n >= 12)
		most = maxi(most, n)
	print("NOTE  a beginner makes three hops %d%% of the time; a practised paw seven %d%%, twelve %d%%, %d at most" % [three / 20, seven / 20, twelve / 20, most])
	check(three > 1500 and seven > 1000 and seven < 1950 and twelve > 10 and twelve < 260, "three is easy, seven is good, twelve is a day to remember")
	check(Stones.hops_for(50.0, -0.09, -90.0, 9.0) <= Stones.MOST, "never more than %d" % Stones.MOST)
	check(is_equal_approx(Stones.moment(Stones.FULL), 1.0) and Stones.moment(0.0) < 0.01 and absf(Stones.moment(Stones.FULL * 1.5) - 0.5) < 0.01, "the ring fills and empties again")


func _throwing() -> void:
	_pack({"stone": 6})
	me().teleport(_sand())
	me().yaw = 0.0
	me().pitch = -0.12
	me().hold_item("stone")
	await wait(0.4)
	check(me().hands.keys.contains("Skip it over the water"), "a stone by the water says so: %s" % me().hands.keys)
	press("reel")
	await until(func() -> bool: return play.stones._draw >= Stones.FULL - 0.02, 3.0)
	check(play.stones._ring.visible, "the ring shows the moment")
	press("reel", false)
	await until(func() -> bool: return not play.stones._throws.is_empty(), 1.0)
	check(play.stones._throws.size() == 1 and Save.count("stone") == 5, "it's in the air and one less in the pack")
	var row: Array = play.stones._throws[0]
	var points: PackedVector3Array = row[1]
	var wet := true
	for i in range(1, points.size()):
		wet = wet and world.terrain.height(points[i].x, points[i].z) < 0.0
	check(points.size() - 1 >= 7 and wet, "%d hops, every one on water" % (points.size() - 1))
	noted.clear()
	await wait(5.5)
	check(noted.any(func(l: String) -> bool: return l.begins_with(Stones.HOPS[points.size() - 1])), "it counts for us: %s" % [noted])
	check(play.stones.today().get("hops", 0) == points.size() - 1 and play.stones.today().name == "Clover", "and that's the best of today")
	# Away from the water a stone is a stone.
	await until(func() -> bool: return play.stones._throws.is_empty(), 8.0)       # somebody round may be throwing it back
	me().yaw = PI
	await wait(0.3)
	await tap("reel")
	await wait(0.4)
	check(play.stones._throws.is_empty() and Save.count("stone") + int(play.stones._throws.size()) >= 5, "no throwing at the beach")


func _best() -> void:
	var stone := play.stones.stone
	check(stone._number.text == str(play.stones.today().hops) and stone._name_.text == "Clover", "it's painted on the round stone")
	check(world.terrain.height(stone.position.x, stone.position.z) > 0.12 and world.terrain.height(stone.position.x, stone.position.z) < 1.2, "which lies at the edge of the beach: %.2f m over the sea" % world.terrain.height(stone.position.x, stone.position.z))
	me().teleport(stone.global_position + stone.global_basis * Vector3(0, 0.3, -2.4))
	await wait(0.4)
	face(stone.global_position + Vector3.UP * 0.45)
	await wait(0.3)
	check(me().hands.prompt.begins_with("Best stone today: Clover"), "looking at it reads it: %s" % me().hands.prompt)
	var kept := play.save_state()
	Clock.now += Clock.DAY
	await wait(0.4)
	check(play.stones.today().is_empty() and stone._number.text.is_empty(), "in the morning it's clean again")
	Clock.now -= Clock.DAY
	play.load_state(kept)
	check(not play.stones.today().is_empty(), "a world opened the same day still has it")
	play.stones.load_state({"day": "x", "hops": 4000, "name": 7})
	check(play.stones.best.is_empty(), "nonsense in a save is nothing")


# ------------------------------------------------------------------ the ones who live here

func _pastimes() -> void:
	me().rest_paws()
	var seen := {}
	for day in range(2, 8):
		for part: float in [0.46, 0.66]:
			Clock.now = Clock.DAY * (day + part)
			await wait(1.1)
			var here := {}
			for site: IsleSite in world.isles.sites.values():
				var what := play.pastimes.of_islander(site.index)
				if what:
					here[what] = int(here.get(what, 0)) + 1
					seen[what] = true
			if part > 0.6:
				check(here.get(Pastimes.MUSIC, 0) >= 1 or world.isles.raining(), "day %d: somebody plays by their fire" % (day + 1))
				if here.get(Pastimes.MUSIC, 0) > 0:
					var it: Band.Player_ = play.band.on.values()[0]
					check(it.key < 0 and it.item == PlayThings.FLUTE and Tunes.known(it.song), "on a flute: %s" % Tunes.SONGS[it.song].name)
	check(seen.has(Pastimes.KITES) and seen.has(Pastimes.STONES), "and in those days one flew a kite and one skipped stones: %s" % [seen.keys()])
	# From far away they're where their day has them, not where their body was seen last.
	for site: IsleSite in world.isles.sites.values():
		if site.home.distance_to(me().global_position) > 80.0:
			var there: Vector3 = site.actor.schedule(Clock.now).at
			check(play.pastimes.where(Pastimes.ISLE - site.index).distance_to(there) < 0.5, "music comes from their own island")
			break
	# Join in, and it's their song at their bar.
	for site: IsleSite in world.isles.sites.values():
		if play.pastimes.of_islander(site.index) == Pastimes.MUSIC:
			me().teleport(site.seat + Vector3.UP * 0.3)
			await wait(0.5)
			await _hold_down(PlayThings.RATTLE)
			press("reel")
			await wait(0.5)
			var theirs: Band.Player_ = play.band.on[Pastimes.ISLE - site.index]
			var ours: Band.Player_ = play.band.on.get(me().id)
			check(ours != null and ours.song == theirs.song and ours.since == theirs.since, "sit down and join in: the same song at the same bar")
			var was := theirs.song
			await tap("turn")
			await wait(0.7)
			check(theirs.song == (was + 1) % Tunes.SONGS.size() and theirs.song == play.band.on[me().id].song, "they follow when we take another")
			press("reel", false)
			await wait(0.3)
			break
	# Somebody plays on an island: whoever lives there comes over, and goes back after.
	Clock.now = Clock.DAY * (Clock.day() + 0.27)
	await wait(0.8)
	for site: IsleSite in world.isles.sites.values():
		var home: Vector3 = site.actor.schedule(Clock.now).at
		var by := home
		for i in 12:
			by = home + Vector3(sin(TAU * i / 12.0), 0, cos(TAU * i / 12.0)) * 8.0
			by.y = world.terrain.height(by.x, by.z) + 0.1
			if by.y > 0.6 and b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(home + Vector3.UP * 0.8, by + Vector3.UP * 0.8, World.SOLID)).is_empty():
				break
		me().teleport(by)
		await _hold_down(PlayThings.GUITAR)
		press("reel")
		await wait(Listeners.SOON + 5.5)
		var near := site.actor.position.distance_to(me().global_position)
		check(near < 3.6 and play.listeners._moved.has(site.actor.critter), "the islander comes over and dances: %.1f m" % near)
		press("reel", false)
		await wait(4.5)
		check(site.actor.position.distance_to(home) < 0.8, "and goes back when it's over")
		break
	# A neighbour with a free afternoon.
	Clock.now = Clock.DAY * (Clock.day() + 0.42)
	var from := _sand(Vector3(-2.0, 0, -22.0))
	world.neighbours.homes[701] = {"who": "reed", "mat": 0, "at": from, "plan": NeighbourPose.still(from, NeighbourPose.WAIT), "phase": "", "day": Clock.day(), "leaving": false}
	var fun := play.pastimes.errand(701, "visit")
	check(not fun.is_empty() and fun.job in [Pastimes.KITES, Pastimes.STONES] and (fun.at as Vector3).y < 1.7, "a neighbour goes down to the water for it: %s" % fun)
	world.neighbours.homes.clear()
	me().teleport(PIER)
	await wait(0.6)


## Thirty-two kites and as many who play, in one place.
func _speed() -> void:
	for i in 32:
		Net.roster[100 + i] = {"name": "Moss", "color": 0, "look": {}}
	Net.roster_changed.emit()
	await get_tree().process_frame
	for i in 32:
		var p: Player = world.players[100 + i]
		p.net_position = PIER + Vector3(-1.2 + 0.35 * (i % 8), 0, 0.8 * (i / 8))
		p.global_position = p.net_position
		p.held = "item"
		p.held_item = PlayThings.KITE if i < 16 else PlayThings.SOUNDS.keys()[i % 4]
		play.kites._flies(100 + i, i % 6, i % 6, 10.0 + i * 0.3, Clock.now)
		if i >= 16:
			play.band._plays(100 + i, p.held_item, i % 5, Clock.now, Band.NONE)
	await wait(1.0)
	var began := Time.get_ticks_usec()
	for i in 60:
		play._process(1.0 / 60.0)
	var ms := (Time.get_ticks_usec() - began) / 60000.0
	print("NOTE  32 kites and 16 instruments: %.2f ms a frame" % ms)
	check(ms < 9.0, "32 kites and 16 who play are drawn in %.2f ms a frame on this slow setting" % ms)
	await wait(0.8)
	check(play.band._voices.filter(func(v: Array) -> bool: return v[1] != 0).size() <= Band.VOICES, "never more than %d parts sound at once" % Band.VOICES)
	for i in 32:
		Net.roster.erase(100 + i)
	Net.roster_changed.emit()
	await wait(1.4)
	check(play.band.on.keys().all(func(k: int) -> bool: return k < 100) and play.kites.up.keys().all(func(k: int) -> bool: return k < 100), "when they go their music and kites go with them")


## The world closed and opened again.
func _again() -> void:
	play.kites._hang([31, 2, 3, 9.0, Present.my_token(), "Clover", 0, 0, Vector3(0.0, 3.2, -40.0)])
	play.stones._best_is({"day": Clock.day(), "hops": 8, "name": "Clover"})
	play.kites._owed[Present.my_token()] = 2
	world.save_world()
	Net.leave()
	await wait(0.5)
	check(play.kites.tied.is_empty(), "the sky is empty on the title screen")
	Save.pack = {}
	Net.play_solo()
	await wait(0.6)
	check(play.kites.tied.size() == 1 and play.kites.tied.values()[0].shape == 2, "a kite that was tied up flies again")
	check(play.stones.today().get("hops", 0) == 8, "and the best stone of today is still painted there")
	await wait(1.2)
	check(play.kites._owed.is_empty() and Save.count(PlayThings.KITE) == 2, "two that were owed to us came home: %s" % [Save.pack])


# ------------------------------------------------------------------ two players

func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT), "max_players": 4}).is_empty(), "the world opens")
	await wait(0.4)
	_calm()
	open_test_ideas()
	world.neighbours.set_process(false)
	Clock.now = Clock.DAY * 0.42
	me().teleport(PIER)
	if not await until(func() -> bool: return world.players.size() == 2, 40.0):
		check(false, "a friend joins")
		return
	var guest: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	# One begins, the other falls in.
	await _hold_down(PlayThings.GUITAR)
	press("reel")
	await wait(3.3)
	_mark("host_plays")
	check(await until(func() -> bool: return play.band.on.has(guest.id), 12.0), "Moss joins in")
	await wait(1.5)
	var ours: Band.Player_ = play.band.on[me().id]
	var theirs: Band.Player_ = play.band.on[guest.id]
	check(ours.song == theirs.song and ours.since == theirs.since, "both are in one song from one moment")
	var sounding := play.band._voices.filter(func(v: Array) -> bool: return v[1] != 0 and v[0].playing)
	check(sounding.size() == 2, "two parts sound: %d" % sounding.size())
	if sounding.size() == 2:
		var apart := absf(sounding[0][0].get_playback_position() - sounding[1][0].get_playback_position())
		check(apart < 0.03, "%.4f s apart in what we hear" % apart)
		var off := absf(sounding[0][0].get_playback_position() + AudioServer.get_time_since_last_mix() - play.band.place(ours))
		check(minf(off, Tunes.length(ours.song) - off) < 0.12, "and %.3f s from the world's time" % off)
	_mark("compare")
	check(await until(func() -> bool: return play.band.on.has(me().id) and play.band.on[me().id].song == 1, 10.0), "Moss takes the next song and we go along")
	await _until_mark("far")
	await wait(1.0)
	press("reel", false)
	await wait(0.4)
	press("reel")
	await wait(0.8)
	check(play.band.on[me().id].since != play.band.on[guest.id].since, "far apart they are two bands")
	check(play.band._voices.filter(func(v: Array) -> bool: return v[1] == guest.id).is_empty(), "and we only hear ours")
	press("reel", false)
	_mark("far_done")
	# Kites, stones, and what a guest might try.
	await _until_mark("kite_up", 20.0)
	check(play.kites.up.has(guest.id) and play.kites.up[guest.id].shape == 3, "Moss's kite is up")
	await _until_mark("tied", 20.0)
	check(play.kites.tied.size() == 1 and not play.kites.up.has(guest.id), "asked twice, one kite hangs there: %d" % play.kites.tied.size())
	check(play.kites.tied.values()[0].token == Pets.owner_token(guest.id), "and it's hers")
	_pack({})
	play.kites._ask_untie.rpc_id(1, play.kites.tied.keys()[0])
	await wait(0.4)
	check(play.kites.tied.size() == 1 and Save.count(PlayThings.KITE) == 0, "nobody else can take it")
	_mark("tied_seen")
	await _until_mark("tricks", 20.0)
	await wait(0.6)
	check(int(play.stones.today().get("hops", 0)) <= Stones.MOST, "no throw makes more than %d hops: %s" % [Stones.MOST, play.stones.today()])
	check(play.kites.up.is_empty() and play.band.on.keys().all(func(k: int) -> bool: return k <= 0 or Tunes.known(play.band.on[k].song)), "made-up shapes and songs are nothing")
	_mark("tricks_seen")
	# She goes, the post goes, she comes back.
	await until(func() -> bool: return world.players.size() == 1, 20.0)
	b._remove.rpc(play.kites.tied.values()[0].piece)
	await wait(1.6)
	check(play.kites.tied.is_empty() and play.kites._owed.size() == 1, "her post is gone while she's away: her kite waits for her")
	play.kites._hang([77, 5, 1, 9.0, Present.my_token(), "Hazel", 0, 0, Vector3(1.0, 3.2, -44.0)])
	await _hold_down(PlayThings.FLUTE)
	press("reel")
	await wait(0.5)
	_mark("come_back")
	await _until_mark("guest_done", 40.0)
	press("reel", false)


func _guest() -> void:
	Save.player_name = "Moss"
	await wait(1.2)
	var in_ := false
	for i in 20:
		if Net.join("127.0.0.1:%d" % coop_port(PORT)) == "" and await until(func() -> bool: return Net.active and world.players.size() == 2 and me() != null, 4.0):
			in_ = true
			break
		await wait(0.5)
	if not in_:
		check(false, "she gets in")
		return
	_calm()
	var host: Player = world.players[1]
	me().teleport(PIER + Vector3(1.0, 0, 2.5))
	await _hold_down(PlayThings.FLUTE)
	await _until_mark("host_plays")
	press("reel")
	await _until_mark("compare")
	var ours: Band.Player_ = play.band.on.get(me().id)
	var theirs: Band.Player_ = play.band.on.get(1)
	check(ours != null and theirs != null and ours.song == theirs.song and ours.since == theirs.since, "she falls into Hazel's song")
	var sounding := play.band._voices.filter(func(v: Array) -> bool: return v[1] != 0 and v[0].playing)
	if sounding.size() == 2:
		var apart := absf(sounding[0][0].get_playback_position() - sounding[1][0].get_playback_position())
		check(apart < 0.03, "on her computer the two parts are %.4f s apart" % apart)
	else:
		check(false, "two parts sound for her: %d" % sounding.size())
	await tap("pick_piece")
	check(await until(func() -> bool: return play.band.on[1].song == 1, 4.0), "her next song is Hazel's too")
	await wait(1.0)
	press("reel", false)
	await wait(0.3)
	me().teleport(_sand(Vector3(12.0, 0, -8.0)))
	await wait(0.8)
	press("reel")
	await wait(0.5)
	_mark("far")
	await _until_mark("far_done")
	press("reel", false)
	await wait(0.3)

	# A kite to a post, asked for twice.
	var at := _sand() + Vector3(0, 0, 2.0)
	at.y = world.terrain.height(at.x, at.z)
	me().teleport(_sand())
	await wait(0.8)
	b.said.connect(func(line: String) -> void: print("NOTE  said: ", line))
	_pack({PlayThings.KITE: 1, "wood": 5, "fibre": 5})
	Save.tools = ["rod", "hammer"]
	var why := b.build("flag_post", Vector3i.ZERO, 0, at, 0.0)
	check(why.is_empty(), "she sets up a post %s" % why)
	check(await until(func() -> bool: return b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "flag_post"), 4.0), "and it stands")
	Save.play_book["shape"] = 3
	me().hold_item(PlayThings.KITE)
	await _fly()
	check(play.kites.up.has(me().id), "her kite is up")
	await wait(1.0)
	_mark("kite_up")
	for p: Base.Piece in b.pieces.values():
		if p.kind == "flag_post":
			at = p.pos
	me().teleport(at + Vector3(0.2, 0.1, -1.9))
	await wait(0.4)
	face(at + Vector3.UP * 1.1)
	await wait(0.4)
	var piece := me().hands.aimed_piece()
	check(piece != null and piece.kind == "flag_post", "she looks at the post")
	if piece != null:
		var spot: Vector3 = me().hands._piece_hit.position
		play.kites._waits = true
		Save.take({PlayThings.KITE: 1})
		play.kites._ask_tie.rpc_id(1, piece.id, 0, spot)
		play.kites._ask_tie.rpc_id(1, piece.id, 0, spot)
	await wait(0.8)
	check(play.kites.tied.size() == 1 and Save.count(PlayThings.KITE) == 0, "one kite, one knot")
	_mark("tied")
	await _until_mark("tied_seen")
	# Tricks.
	_pack({"stone": 3, PlayThings.KITE: 1})
	play.kites._ask_fly.rpc_id(1, 99, 0, 12.0)
	play.kites._ask_fly.rpc_id(1, 1, 99, 12.0)
	play.kites._ask_fly.rpc_id(1, 1, 1, NAN)
	play.band._ask_play.rpc_id(1, PlayThings.FLUTE, 99, 0)
	play.band._ask_play.rpc_id(1, "stone", 0, 0)
	play.band._ask_play.rpc_id(1, PlayThings.FLUTE, 0, 5000)
	play.listeners._pick_up.rpc_id(1, 1)
	var stones := Save.count("stone")
	play.stones._ask_throw.rpc_id(1, me().eye(), 0.0, -0.1, 4000.0)
	Save.take({"stone": 1})
	for i in 6:
		if i < 1:
			Save.take({"stone": 1})
		play.stones._ask_throw.rpc_id(1, Vector3(300, 2, 300), 0.0, -0.1, 1.0)
	await wait(1.4)
	check(Save.count("stone") >= stones, "throws the host refuses give the stone back: %d of %d" % [Save.count("stone"), stones])
	check(int(play.stones.today().get("hops", 0)) <= Stones.MOST, "and no record is made up")
	_mark("tricks")
	await _until_mark("tricks_seen")
	_pack({})
	Net.leave()
	await wait(0.5)
	await _until_mark("come_back", 40.0)
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	if not await until(func() -> bool: return Net.active and world.players.size() == 2 and me() != null, 16.0):
		check(false, "she comes back")
		_mark("guest_done")
		return
	_calm()
	check(await until(func() -> bool: return Save.count(PlayThings.KITE) == 1, 5.0), "her kite came home to her: %s" % [Save.pack])
	check(await until(func() -> bool: return play.kites.tied.size() == 1 and play.kites.tied.values()[0].by == "Hazel", 4.0), "coming late she sees Hazel's kite in the sky")
	check(await until(func() -> bool: return play.band.on.has(1), 4.0), "and hears Hazel play")
	me().teleport(PIER + Vector3(0.8, 0, 1.0))
	await wait(1.2)
	sounding = play.band._voices.filter(func(v: Array) -> bool: return v[1] == 1 and v[0].playing)
	if sounding.size() == 1:
		var it: Band.Player_ = play.band.on[1]
		var off := absf(sounding[0][0].get_playback_position() + AudioServer.get_time_since_last_mix() - play.band.place(it))
		check(minf(off, Tunes.length(it.song) - off) < 0.12, "at the right bar, %.3f s off" % off)
	else:
		check(false, "Hazel's flute sounds for her")
	_mark("guest_done")
	await wait(0.3)
