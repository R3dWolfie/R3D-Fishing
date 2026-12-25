class_name Festivals
extends Node3D
## One festival a season, on its fourth day, from sunrise to the next sunrise. The
## decorations are scenery placed from code at fixed spots, the same on every screen,
## with nothing solid in anyone's way. The host keeps who has had their soup, their
## gift and their lanterns.

signal said(line: String)

const SWIM := -4
const FIRE_AT := Vector2(3.9, -24.6)              # on the sand beside the pier ramp
const TREE_AT := Vector2(-4.1, -24.8)
const BASKET_AT := Vector3(-0.8, Scenery.DECK, -60.2)
const POSTS := [-29.5, -35.5, -41.5, -47.5, -53.5, -59.5]
const RAIL := Scenery.PIER_HALF - 0.1
const REACH := 3.4
const LANTERNS_EACH := 3
const LANTERN_LIMIT := 40
const LANTERN_SPEED := 0.3
const ISLANDER_LANTERNS := 8
const STAR_FISH := 14
const SOUP := {"lantern_soup": 1}
const SWIM_START := Vector3(5.5, 0, -40)
const SWIM_BUOYS := [Vector3(13, 0, -37), Vector3(21, 0, -41), Vector3(22, 0, -49), Vector3(13, 0, -50), Vector3(5.5, 0, -46)]

var world: World
var showing := -1                 # which festival is dressed here
var shown_day := 0
var taken := {}                   # host: "day what token" -> how many
var lanterns: Array = []          # [x, z, world time, colour], tonight's floating lanterns
var _decor: Node3D
var _floats: Array[MeshInstance3D] = []
var _note: Node3D
var _tick := 0.0
var _rates := {}                  # host: peer -> when they may ask again, in game seconds
var _clock := 0.0
var _star_day := 0                # host: the night the star fish were let in
var _started := false


func reset() -> void:
	_started = false
	_undress()
	taken = {}
	lanterns = []
	_rates.clear()
	_star_day = 0
	_draw_floats()


func begin() -> void:
	_started = true
	_tick = 0.0


func save_state() -> Dictionary:
	var day := Clock.day()
	var kept := {}
	# Only today's and yesterday's records matter.
	for key: String in taken:
		if int(key.get_slice(" ", 0)) >= day - 1:
			kept[key] = taken[key]
	return {"taken": kept}


func load_state(data: Dictionary) -> void:
	var raw: Variant = data.get("taken", {})
	taken = {}
	if raw is Dictionary:
		for key: Variant in raw:
			if key is String and (raw[key] is int or raw[key] is float):
				taken[key] = int(raw[key])


func send_to(peer: int) -> void:
	_set_lanterns.rpc_id(peer, lanterns)


func _process(delta: float) -> void:
	_clock += delta
	if not Net.active or not _started:
		if showing >= 0:
			_undress()
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.0
		_check()
	if not _floats.is_empty():
		_move_floats()


## Once a second: dress or undress, crowns, the note, and the host's star fish.
func _check() -> void:
	var fest := Seasons.festival_now()
	var day := Clock.day()
	if fest != showing or (fest >= 0 and day != shown_day):
		_undress()
		if fest >= 0:
			_dress(fest, day)
		if multiplayer.is_server():
			lanterns = []
			_set_lanterns.rpc(lanterns)
	if not Net.dedicated:
		_crowns(fest == Seasons.SPRING)
		_board_note(day)
	if multiplayer.is_server():
		_star_fish(fest == Seasons.WINTER and Clock.is_night(), day)
	if fest == Seasons.SUMMER and _floats.size() != lanterns.size() + _islander_lanterns().size():
		_draw_floats()


# ------------------------------------------------------------------ the look

func _dress(fest: int, day: int) -> void:
	showing = fest
	shown_day = day
	if Net.dedicated:
		if fest == Seasons.SUMMER:
			world.racing.day_course(SWIM, _swim_course(), null)
		return
	_decor = Node3D.new()
	_decor.name = "Decorations"
	add_child(_decor)
	match fest:
		Seasons.SPRING: _blossom_day()
		Seasons.SUMMER: _long_light()
		Seasons.AUTUMN: _lantern_night()
		Seasons.WINTER: _star_fishing()
	for site: IsleSite in world.isles.sites.values():
		_island(site, fest)


func _undress() -> void:
	if showing == Seasons.SUMMER:
		world.racing.day_course(SWIM, {}, null)
	showing = -1
	shown_day = 0
	if _decor != null:
		_decor.queue_free()
		_decor = null
	_floats.clear()
	_crowns(false)


func _ground(at: Vector2, lift := 0.0) -> Vector3:
	return Vector3(at.x, world.terrain.height(at.x, at.y) + lift, at.y)


func _post_top(side: float, z: float) -> Vector3:
	return Vector3(side * RAIL, Scenery.DECK + 0.45, z)


func _blossom_day() -> void:
	for side: float in [-1.0, 1.0]:
		for i in POSTS.size() - 1:
			FestivalLooks.show(_decor, FestivalLooks.garland(_post_top(side, POSTS[i]), _post_top(side, POSTS[i + 1]), 0.42, i), Vector3.ZERO)
	for at: Vector2 in [Vector2(2.6, -26.6), Vector2(-2.6, -26.6), Vector2(-6.4, -16.2), Vector2(-12.6, -16.2)]:
		FestivalLooks.show(_decor, FestivalLooks.flower_pot(), _ground(at), at.x)


func _long_light() -> void:
	FestivalLooks.show(_decor, FestivalLooks.lantern_basket(), BASKET_AT, 0.3)
	for side: float in [-1.0, 1.0]:
		for i in range(3, POSTS.size() - 1):
			FestivalLooks.show(_decor, FestivalLooks.fairy_lights(_post_top(side, POSTS[i]), _post_top(side, POSTS[i + 1]), 0.3), Vector3.ZERO)
	world.racing.day_course(SWIM, _swim_course(), _decor)
	_draw_floats()


func _lantern_night() -> void:
	var fire := _ground(FIRE_AT)
	FestivalLooks.show(_decor, FestivalLooks.soup_fire(), fire, 0.4)
	_light(fire + Vector3(0, 0.6, 0), Color("ffb066"), 7.0, 1.4)
	for i in 5:
		var a := 1.9 + i * 0.55
		FestivalLooks.show(_decor, FestivalLooks.pumpkin(i % 2 == 0), _ground(FIRE_AT + Vector2(cos(a), sin(a)) * 1.5), a + PI * 0.5)
	for at: Vector2 in [Vector2(-2.5, -26.8), Vector2(-7.0, -16.4), Vector2(-12.0, -16.6)]:
		FestivalLooks.show(_decor, FestivalLooks.pumpkin(true), _ground(at), PI)
	var hang := Scenery.moving(Scenery.Motion.HANG)
	for side: float in [-1.0, 1.0]:
		for i in POSTS.size():
			var top := _post_top(side, POSTS[i]) + Vector3(0, 0.02, 0)
			FestivalLooks.show(_decor, FestivalLooks.pole(0.75), top - Vector3(0, 0.3, 0))
			FestivalLooks.show(_decor, FestivalLooks.paper_lantern(i + (1 if side > 0 else 0)), top + Vector3(side * 0.12, 0.42, 0), 0.0, hang)
	for spot: Vector3 in _tree_spots(Vector3(0, 0, -20), 55.0, 10):
		FestivalLooks.show(_decor, FestivalLooks.paper_lantern(int(spot.x * 7.0)), spot, 0.0, hang).scale = Vector3.ONE * 1.5


func _star_fishing() -> void:
	var tree := _ground(TREE_AT)
	FestivalLooks.show(_decor, FestivalLooks.star_tree(), tree, 0.5)
	_light(tree + Vector3(0, 1.8, 0), Color("ffe2a8"), 6.0, 0.9)
	for side: float in [-1.0, 1.0]:
		for i in POSTS.size() - 1:
			FestivalLooks.show(_decor, FestivalLooks.fairy_lights(_post_top(side, POSTS[i]), _post_top(side, POSTS[i + 1]), 0.35), Vector3.ZERO)


## A little of each festival on every island, beside the islander's fire.
func _island(site: IsleSite, fest: int) -> void:
	var spots: Array[Vector3] = []
	for by: Vector2 in [Vector2(2.2, -1.6), Vector2(-2.2, -1.8), Vector2(2.4, 2.0), Vector2(-2.0, 2.2)]:
		var at := site.fire + Vector3(by.x, 0, by.y)
		at.y = world.terrain.height(at.x, at.z)
		if not site.blocks(at, 0.4) and at.y > 0.3:
			spots.append(at)
	for i in mini(spots.size(), 2):
		var at := spots[i]
		match fest:
			Seasons.SPRING:
				FestivalLooks.show(_decor, FestivalLooks.flower_pot(), at, i * 1.3)
			Seasons.SUMMER:
				FestivalLooks.show(_decor, FestivalLooks.pole(1.6), at)
				FestivalLooks.show(_decor, FestivalLooks.paper_lantern(site.index + i), at + Vector3(0.1, 1.62, 0), 0.0, Scenery.moving(Scenery.Motion.HANG))
			Seasons.AUTUMN:
				FestivalLooks.show(_decor, FestivalLooks.pumpkin(i == 0), at, i * 2.0)
			Seasons.WINTER:
				FestivalLooks.show(_decor, FestivalLooks.pole(1.4), at)
				FestivalLooks.show(_decor, FestivalLooks.fairy_lights(at + Vector3(0, 1.42, 0), at + Vector3(0.6, 0.15, 0.4), 0.1), Vector3.ZERO)


## Places under the crowns of standing trees near a spot, for lanterns to hang from.
func _tree_spots(near: Vector3, reach: float, most: int) -> Array[Vector3]:
	var found: Array = []
	var h := world.harvest
	for i in h.spots.size():
		if h.kinds[i] not in ["palm", "pine"] or not h.is_there(i):
			continue
		var d := Vector2(h.spots[i].x - near.x, h.spots[i].z - near.z).length()
		if d < reach:
			found.append([d, i])
	found.sort()
	var out: Array[Vector3] = []
	for pair: Array in found.slice(0, most):
		var i: int = pair[1]
		var node: Node3D = h._nodes[i]
		var crown := Vector3(1.89, 4.6, 0) if h.kinds[i] == "palm" else Vector3(0, 2.35, 0)
		var out_by := 1.25 if h.kinds[i] == "palm" else 1.0
		var turn := float(i % 5) * 1.3
		out.append(node.transform * (crown + Vector3(cos(turn), 0, sin(turn)) * out_by))
	return out


func _light(at: Vector3, colour: Color, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.omni_range = reach
	light.light_energy = energy
	light.position = at
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	light.distance_fade_length = 12.0
	_decor.add_child(light)


func _swim_course() -> Dictionary:
	var gates := []
	var last := SWIM_START
	for target: Vector3 in SWIM_BUOYS:
		gates.append(RaceCourses._gate(target, Vector3.UP.cross(target - last).normalized(), RaceCourses.PASS))
		last = target
	return {"name": "Long light swim", "at": SWIM_START, "gates": gates, "dive": false, "rev": "festival1"}


## Flower crowns for the islanders and neighbours on Blossom day.
func _crowns(on: bool) -> void:
	var heads: Array[Node3D] = []
	for site: IsleSite in world.isles.sites.values():
		if site.actor != null and site.actor.critter != null:
			heads.append(site.actor.critter.head)
	for actor: NeighbourActor in world.neighbours.actors.values():
		if is_instance_valid(actor) and actor.critter != null:
			heads.append(actor.critter.head)
	for actor: NeighbourActor in world.bay.folk.actors.values():
		if is_instance_valid(actor) and actor.critter != null:
			heads.append(actor.critter.head)
	var visitor: NeighbourActor = world.neighbours.visits.actor
	if visitor != null and is_instance_valid(visitor) and visitor.critter != null:
		heads.append(visitor.critter.head)
	for head: Node3D in heads:
		var crown := head.get_node_or_null("FestivalCrown")
		if on and crown == null:
			# A hat gets its flowers round the band instead.
			var critter := head.get_parent().get_parent() as Critter
			var hat: bool = critter != null and critter.look.get("wear", {}).has("hat")
			var ring := FestivalLooks.show(head, FestivalLooks.crown(), Vector3(0, 0.13 if hat else 0.0, 0), 0.0, null, 60.0)
			ring.scale = Vector3.ONE * (1.14 if hat else 1.0)
			ring.name = "FestivalCrown"
		elif not on and crown != null:
			crown.queue_free()


## A small card on the notice board in the days before a festival and on the day.
func _board_note(day: int) -> void:
	var board := world.contest.board
	var wait := Seasons.days_to_festival(day)
	var wanted := board != null and wait <= 3
	if _note != null and (not wanted or not is_instance_valid(_note) or _note.get_parent() != board):
		if is_instance_valid(_note):
			_note.queue_free()
		_note = null
	if not wanted:
		return
	if _note == null:
		_note = Node3D.new()
		_note.name = "FestivalNote"
		board.add_child(_note)
		_note.position = Vector3(-0.83, 2.21, 0.236)          # it leans on two of the knobs
		_note.rotation.z = 0.16
		FestivalLooks.show(_note, FestivalLooks.note_card(), Vector3.ZERO, 0.0, null, 40.0)
		var words := RaceLooks.text(_note, Vector3(0, -0.01, 0.012 + RaceLooks.ON), 0.0042, RaceLooks.INK, 30)
		words.name = "Words"
	var fest := Seasons.of(day + wait)
	var label: Label3D = _note.get_node("Words")
	label.text = "%s\n%s" % [Seasons.FESTIVALS[fest], "today" if wait == 0 else ("tomorrow" if wait == 1 else "in %d days" % wait)]
	RaceLooks.fit_lines(label, 0.56, 28)


# ------------------------------------------------------------------ lanterns on the sea

## The islanders send a few of their own out at dusk, so the sea is never empty.
func _islander_lanterns() -> Array:
	if showing != Seasons.SUMMER:
		return []
	var dusk := (floorf(Clock.now / Clock.DAY) + Clock.NIGHT_AT - 0.08) * Clock.DAY
	var out := []
	for i in ISLANDER_LANTERNS:
		var born := dusk + i * 7.0
		if Clock.now >= born:
			out.append([-6.0 + i * 1.7, -62.5 - (i % 3) * 0.8, born, i])
	return out


func _draw_floats() -> void:
	for mi: MeshInstance3D in _floats:
		if is_instance_valid(mi):
			mi.queue_free()
	_floats.clear()
	if _decor == null or Net.dedicated or showing != Seasons.SUMMER:
		return
	for entry: Array in _islander_lanterns() + lanterns:
		var boat := FestivalLooks.show(_decor, FestivalLooks.float_lantern(true), Vector3(entry[0], 0, entry[1]), float(entry[3]), null, 240.0)
		boat.scale = Vector3.ONE * 1.5
		_floats.append(boat)
	_move_floats()


func _move_floats() -> void:
	var all := _islander_lanterns() + lanterns
	for i in mini(all.size(), _floats.size()):
		var entry: Array = all[i]
		var at := float_at(entry, Clock.now)
		_floats[i].position = at
		_floats[i].rotation.y = float(entry[3]) + sin(Clock.now * 0.4 + i) * 0.3


## Where a lantern is at a world time: out to sea, slowly, bobbing on the waves.
static func float_at(entry: Array, at: float) -> Vector3:
	var age := maxf(0.0, at - float(entry[2]))
	var turn := (fposmod(float(entry[3]) * 0.618, 1.0) - 0.5) * 1.2
	var p := Vector3(float(entry[0]), 0, float(entry[1])) + Vector3(sin(turn), 0, -cos(turn)) * age * LANTERN_SPEED
	p.x += sin(age * 0.21 + float(entry[3])) * 0.6
	p.y = Ocean.height(p.x, p.z) + 0.02
	return p


@rpc("authority", "reliable", "call_local")
func _set_lanterns(list: Array) -> void:
	lanterns = []
	for entry: Variant in list:
		if entry is Array and entry.size() == 4:
			lanterns.append(entry)
	_draw_floats()


# ------------------------------------------------------------------ star fish

func _star_fish(out: bool, day: int) -> void:
	var species := FishDB.ids().find(FestivalLooks.STAR_FISH_ID)
	if species < 0:
		return
	if out and _star_day != day:
		_star_day = day
		for i in STAR_FISH:
			world.shoal._add_fish(species, -1)
	elif not out and _star_day != 0:
		_star_day = 0
		var shoal := world.shoal
		for r: Dictionary in shoal._respawns.duplicate():
			if r.species == species:
				shoal._respawns.erase(r)
		for f: Shoal.Fish in shoal.fish.values():
			if f.species == species and f.mode != Shoal.Mode.HOOKED:
				shoal.fish.erase(f.id)
				shoal._remove.rpc(f.id)


# ------------------------------------------------------------------ hands

## The prompt for what this player looks at, and E to use it.
func hands(p: Player) -> String:
	if showing < 0 or p.swimming:
		return ""
	match showing:
		Seasons.SPRING:
			var board := world.contest.board
			if board != null and p.held == "item" and Items.FLOWERS.has(p.held_item) and world.isles.aimed(p, board.global_position + Vector3.UP * 1.6, REACH, 0.6, false):
				if Controls.tapped("interact") or Controls.tapped("reel"):
					_ask_flower.rpc_id(1, p.held_item)
				return "LMB  Show your %s at the flower show" % Items.name_of(p.held_item).to_lower()
		Seasons.SUMMER:
			if Clock.sun() < 0.3 and world.isles.aimed(p, BASKET_AT + Vector3.UP * 0.4, REACH, 0.6, false):
				if Controls.tapped("interact"):
					_ask.rpc_id(1, "lantern")
				return "E  Light a paper lantern and let it float"
		Seasons.AUTUMN:
			if world.isles.aimed(p, _ground(FIRE_AT, 0.8), REACH, 0.6, false):
				if Controls.tapped("interact"):
					if Save.room_for(SOUP):
						_ask.rpc_id(1, "soup")
					else:
						said.emit("Your pack is full")
				return "E  Take a bowl of soup"
		Seasons.WINTER:
			if world.isles.aimed(p, _ground(TREE_AT, 0.6), REACH, 0.55, false):
				if Controls.tapped("interact"):
					if Save.room_for(gift()):
						_ask.rpc_id(1, "gift")
					else:
						said.emit("Your pack is full")
				return "E  Open your gift from the islanders"
	return ""


## One of each islander's own crop.
static func gift() -> Dictionary:
	var out := {}
	for person: Dictionary in IsleStories.PEOPLE:
		out[person.crop] = 1
	return out


func _limited(peer: int, ms: int) -> bool:
	if _clock < float(_rates.get(peer, -1.0)):
		return true
	_rates[peer] = _clock + ms * 0.001
	return false


func _key(what: String, peer: int) -> String:
	return "%d %s %s" % [Clock.day(), what, FishingContest.token(peer)]


@rpc("any_peer", "reliable", "call_local")
func _ask(what: String) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	var fest := Seasons.festival_now()
	if p == null or p.swimming or _limited(peer, 700) or FishingContest.token(peer).is_empty():
		return
	var key := _key(what, peer)
	var had: int = taken.get(key, 0)
	match what:
		"lantern":
			if fest != Seasons.SUMMER or Clock.sun() >= 0.3 or not world.isles.aimed(p, BASKET_AT + Vector3.UP * 0.4, REACH + 0.8, 0.4, false):
				return
			if had >= LANTERNS_EACH or lanterns.size() >= LANTERN_LIMIT:
				_tell.rpc_id(peer, "Your lanterns are already out on the water")
				return
			taken[key] = had + 1
			var side := lanterns.size() % 5
			lanterns.append([-2.4 + side * 1.2, -62.6, Clock.now, lanterns.size() + ISLANDER_LANTERNS])
			_set_lanterns.rpc(lanterns)
			_tell.rpc_id(peer, "Your lantern floats out to sea")
		"soup":
			if fest != Seasons.AUTUMN or not world.isles.aimed(p, _ground(FIRE_AT, 0.8), REACH + 0.8, 0.4, false):
				return
			if had > 0:
				_tell.rpc_id(peer, "You've had your bowl. There's more next Lantern night")
				return
			taken[key] = 1
			_given.rpc_id(peer, SOUP, "A warm bowl of soup")
		"gift":
			if fest != Seasons.WINTER or not world.isles.aimed(p, _ground(TREE_AT, 0.6), REACH + 0.8, 0.35, false):
				return
			if had > 0:
				_tell.rpc_id(peer, "You've opened yours. The rest are for the others")
				return
			taken[key] = 1
			_given.rpc_id(peer, gift(), "A gift from the islanders")


@rpc("any_peer", "reliable", "call_local")
func _ask_flower(item: String) -> void:
	if not multiplayer.is_server() or not Net.active or not Items.FLOWERS.has(item):
		return
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	var board := world.contest.board
	var spot := board.global_position if board != null else FishingContest.BOARD_AT
	if p == null or Seasons.festival_now() != Seasons.SPRING or _limited(peer, 500) or not world.isles.aimed(p, spot + Vector3.UP * 1.6, REACH + 0.8, 0.4, false):
		return
	if world.contest.enter_flower(peer, item):
		_entered.rpc_id(peer, item)
	else:
		_tell.rpc_id(peer, "There's a %s in the show from you already" % Items.name_of(item).to_lower())


@rpc("authority", "reliable", "call_local")
func _entered(item: String) -> void:
	# The flower goes only once the host has taken it into the show.
	Save.take({item: 1})
	said.emit("Your %s is in the flower show" % Items.name_of(item).to_lower())


@rpc("authority", "reliable", "call_local")
func _given(items: Dictionary, line: String) -> void:
	var clean := {}
	for item: Variant in items:
		if item is String and Items.LIST.has(item) and items[item] is int and items[item] > 0 and items[item] <= 3:
			clean[item] = items[item]
	world.harvest.got.emit(clean)
	said.emit(line)


@rpc("authority", "reliable", "call_local")
func _tell(line: String) -> void:
	said.emit(line)
