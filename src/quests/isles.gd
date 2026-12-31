class_name Isles
extends Node3D
## Where the islands are and what has changed in this world.

const REACH := 4.0
const PLOT_REACH := 2.45
const REGROW := 0.44
const CLUE_NAMES := {"ribbon": "Read the wind ribbon", "cup": "Look under the cup",
	"tag": "Look at the cloth", "hat": "Find the hat", "measure": "Read the height marks"}
const CLUE_LINES := {"ribbon": "The ribbon points out to sea. Something behind you squeaks.",
	"cup": "The name on the bottom is 'Finch'.", "tag": "Purple wool. It's a bit chewed.",
	"hat": "A purple hat with a hole in it. A small fish swims out.", "measure": "It says 'Tuck, age four'. It's just above the roots."}

var world: World
var land := IsleLand.new()
var quests := IsleQuests.new()
var walks := IsleWalks.new()
var sites: Dictionary = {}
var world_id := ""
var found: Dictionary = {}
var regrow: Dictionary = {}
var plans_known: Array = []
var journal: Dictionary = {}       # host records accepted payments for reconnects
var _tick := 0.0
var _rain := false

signal notice(words: String)
signal changed


func _ready() -> void:
	quests.name = "Talk"
	quests.isles = self
	add_child(quests)
	walks.name = "Walks"
	walks.isles = self
	add_child(walks)
	Controls.photo_pressed.connect(quests.photo)
	quests.delivery.connect(_post)


func configure(data: Dictionary) -> void:
	if data.has("sites"):
		world_id = str(data.get("key", ""))
		found = data.get("found", {})
		regrow = data.get("regrow", {})
		plans_known = data.get("plans", [])
		journal = data.get("journal", {})
		layout(land.tidy(data.sites))
	else:
		layout(land.choose(data.get("pieces", []), data.get("walnuts", [])))
	if world_id.is_empty():
		world_id = Crypto.new().generate_random_bytes(12).hex_encode()


func save() -> Dictionary:
	return {"key": world_id, "sites": land.sites, "found": found, "regrow": regrow,
		"plans": plans_known, "journal": journal}


func reset() -> void:
	quests.reset()
	walks.reset()
	world_id = ""
	found = {}
	regrow = {}
	plans_known = []
	journal = {}
	layout(IsleLand.NONE.duplicate())


func layout(choices: Array) -> void:
	if land.sites == choices:
		return
	var before := land.tiles()
	for site: IsleSite in sites.values():
		remove_child(site)
		site.queue_free()
	sites.clear()
	land.sites = choices
	world.terrain.apply_isles(land, before)
	world.harvest.cover_by_isles(land)
	world.sealife.land_changed()
	for i in choices.size():
		if choices[i] < 0:
			continue
		var site := IsleSite.new()
		site.index = i
		site.center = land.center(i)
		site.world = world
		add_child(site)
		site.setup()
		sites[i] = site
	_refresh_plants()
	_refresh_clues()


func send_to(peer: int) -> void:
	_snapshot.rpc_id(peer, world_id, land.sites, found, regrow, plans_known)
	for site: IsleSite in sites.values():
		if site.actor.visiting.is_finite():
			_visit.rpc_id(peer, site.index, site.actor.visit_peer, site.actor.visiting)
	walks.send_to(peer)


@rpc("authority", "reliable")
func _snapshot(key: String, choices: Array, clues: Dictionary, picked: Dictionary, blueprints: Array) -> void:
	world_id = key
	found = clues
	regrow = picked
	plans_known = blueprints
	layout(land.tidy(choices))
	_refresh_plants()
	_refresh_clues()
	changed.emit()


func zone_at(at: Vector3) -> String:
	var isle := land.which(Vector2(at.x, at.z), true)
	return IsleStories.PEOPLE[isle].isle if isle >= 0 and at.y > -6.0 else ""


func knows_plan(kind: String) -> bool:
	return not IsleCraft.PIECES.has(kind) or kind in plans_known or Rules.on("free_building") or Rules.on("free_ideas")


func blocks(at: Vector3, size: Vector3) -> bool:
	if world.neighbours.houses.blocks(at):
		return true
	for site: IsleSite in sites.values():
		if site.home.distance_squared_to(at) < 32.0 * 32.0 and site.blocks(at, maxf(size.x, size.z) * 0.5):
			return true
	return false


func need_plan(kind: String) -> String:
	var i := IsleCraft.PIECES.keys().find(kind)
	return "A plan from %s" % IsleStories.PEOPLE[i].name if i >= 0 else ""


func learn(kind: String) -> void:
	if multiplayer.is_server() and IsleCraft.PIECES.has(kind) and kind not in plans_known:
		_plan.rpc(kind)


@rpc("authority", "reliable", "call_local")
func _plan(kind: String) -> void:
	if kind not in plans_known:
		plans_known.append(kind)
	changed.emit()
	world.ideas_changed.emit()


func raining() -> bool:
	return _rain


## Whoever eats somewhere, or is on the way there or back, isn't on their island as well.
func mind_diners() -> void:
	for site: IsleSite in sites.values():
		var who: String = IsleStories.PEOPLE[site.index].id
		var out := world.cafe.visits.values().any(func(v: Dictionary) -> bool: return v.who == who) or who in world.print_shop.out()
		if site.note != null:
			site.note.visible = out
		if site.actor.dining and not out:
			site.actor.back_home()
		site.actor.dining = out


## Host: could this one go out for a meal now? Not at night, not from a walk or a visit, and not
## while somebody is on the island: nobody is gone from one moment to the next.
func may_go(who: String) -> bool:
	for site: IsleSite in sites.values():
		if IsleStories.PEOPLE[site.index].id != who:
			continue
		if site.actor.dining or site.actor.visiting.is_finite() or walks.walks.has(site.index) or site.actor.day_pose(Clock.now).job == 4:
			return false
		return not world.players.values().any(func(p: Player) -> bool: return Vector2(player_pos(p).x, player_pos(p).z).distance_to(site.center) < 60.0)
	return false


## Host: the islanders somebody has talked to in this world, whoever it was.
func met() -> Array[String]:
	var out: Array[String] = []
	var books: Array = journal.values().map(func(row: Dictionary) -> Dictionary: return row.get("book", {}))
	for person: Dictionary in IsleStories.PEOPLE:
		if (books + quests._books.values()).any(func(book: Dictionary) -> bool: return book.get("talked", {}).get(person.id, {}).has(world_id)):
			out.append(person.id)
	return out


func island_build(peer: int, kind: String, c: Vector3i, pos: Vector3, paid: Dictionary, from: Dictionary) -> bool:
	var free: bool = Pieces.LIST[kind].slot == "free"
	var at := pos if free else Pieces.center(c)
	if land.which(Vector2(at.x, at.z)) < 0:
		return true
	if not Power.paid_for(Base.price(kind, 0 if free else c.y), paid, from):
		return false
	var player: Player = world.players.get(peer)
	if player == null or player.frozen or player.asleep or quests.limited(peer, "build", 160):
		return false
	return (player_pos(player) + Vector3.UP * Player.EYE).distance_squared_to(at) < pow(Builder.REACH + 1.5, 2)



func player_pos(p: Player) -> Vector3:
	return p.global_position if p.local else p.net_position


func aimed(p: Player, at: Vector3, reach: float, angle: float, occlusion := true) -> bool:
	if p == null or p.frozen or p.asleep or not at.is_finite():
		return false
	var eye := player_pos(p) + Vector3.UP * Player.EYE
	var to := at - eye
	if to.length_squared() > reach * reach or (to.length_squared() > 0.09 and (-p.look_basis().z).dot(to.normalized()) < angle):
		return false
	return not occlusion or open_view(eye, at)


## The same for somebody who stands at `feet`: whichever bit of them is nearest to the look counts, or
## nose to nose, with their chest far below it, nobody could be talked to. `wide` is how far beside
## them still counts, in metres.
func looks_at(p: Player, feet: Vector3, tall: float, reach: float, wide: float, occlusion := true) -> bool:
	if p == null or not feet.is_finite():
		return false
	var eye := player_pos(p) + Vector3.UP * Player.EYE
	var look := -p.look_basis().z
	var flat := Vector2(feet.x - eye.x, feet.z - eye.z)
	var far := flat.length()
	if flat.dot(Vector2(look.x, look.z)) < 0.0:
		return false                       # right behind us
	return aimed(p, nearest_bit(p, feet, tall), reach, maxf(cos(atan2(wide, far)), 0.72), occlusion)


## The bit of somebody standing at `feet` that the player's look comes closest to.
func nearest_bit(p: Player, feet: Vector3, tall: float) -> Vector3:
	var eye := player_pos(p) + Vector3.UP * Player.EYE
	var look := -p.look_basis().z
	var far := Vector2(feet.x - eye.x, feet.z - eye.z).length()
	var high := eye.y - feet.y + look.y / maxf(Vector2(look.x, look.z).length(), 0.05) * far
	return feet + Vector3.UP * clampf(high, 0.45, tall)


func open_view(eye: Vector3, at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(eye, at, World.SOLID)
	return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _mark_for(book: Dictionary, area: IsleSite, id: String) -> Dictionary:
	for story: Dictionary in quests.catalog:
		if story.who != IsleStories.PEOPLE[area.index].id:
			continue
		var s := IsleBook.step(book, story)
		if s.get("kind") == "find" and s.get("mark") == id and book.progress.has(story.id):
			return story
	return {}


func hands(p: Player) -> String:
	if sites.is_empty():
		return ""
	var local := quests.local_book()
	var near := p.global_position
	var flat := Vector2(near.x, near.z)
	for site: IsleSite in sites.values():
		if flat.distance_squared_to(site.center) > 34.0 * 34.0 and near.distance_squared_to(site.actor.visiting) > REACH * REACH:
			continue
		var pose := site.actor.schedule(Clock.now)
		var at: Vector3 = pose.at
		if not p.swimming and looks_at(p, at, site.actor.tall(pose.job), REACH, NeighbourLead.aim(site.actor.walk_plan, p.id)):
			if Controls.tapped("interact"):
				quests.talk(site.index)
			return "E  %s" % ("Let %s sleep" % IsleStories.PEOPLE[site.index].name if pose.job == 4 else "Talk to %s" % IsleStories.PEOPLE[site.index].name)
		for id: String in site.marks:
			if not _mark_for(local, site, id).is_empty() and aimed(p, site.marks[id], 3.5, 0.86):
				if Controls.tapped("interact"):
					_find.rpc_id(1, site.index, id)
				return "E  Look at the hat tie" if id == "hat" and found.has(id) else "E  %s" % CLUE_NAMES[id]
		var seated := _seats(p, site)
		if seated:
			return seated
		for i in site.resources.size():
			var key := _plant_key(site.index, i)
			if not regrow.has(key) and aimed(p, site.resources[i] + Vector3.UP * 0.33, 3.5, 0.88):
				var item: String = IsleStories.PEOPLE[site.index].crop
				if Controls.tapped("interact"):
					if Save.room_for({item: 2}):
						_pick.rpc_id(1, site.index, i)
					else:
						notice.emit("Your pack is full")
				return "E  Pick up %s" % Items.name_of(item).to_lower()
	return ""


## The visitors' log across the fire, the warm spring on Kettle Bank, and the front door.
func _seats(p: Player, site: IsleSite) -> String:
	if p.swimming or not (p.held_item.is_empty() or Smores.ITEMS.has(p.held_item)):
		return ""
	var door := site.home + Vector3(0, 0.92, (2.08 if site.index == 0 else 2.33) + 0.62)
	if aimed(p, door, REACH, 0.88):
		if Controls.tapped("interact"):
			_knock(site, door)
		return "E  Read the note" if site.actor.dining else "E  Knock"
	if aimed(p, site.seat + Vector3.UP * 0.3, REACH, 0.9):
		if Controls.tapped("interact"):
			p.sit_at(site.seat, atan2(-site.seat_face.x, -site.seat_face.z), site.seat - site.seat_face * 0.7 + Vector3.UP * 0.2)
		return "E  Sit by the fire"
	if site.spring.is_finite() and aimed(p, site.spring + Vector3.UP * 0.2, REACH + 2.5, 0.86):
		if Controls.tapped("interact"):
			var spot := site.spring + (Vector3(p.global_position.x, 0, p.global_position.z) - Vector3(site.spring.x, 0, site.spring.z)).limit_length(0.5)
			var face := Vector3(site.spring.x - spot.x, 0, site.spring.z - spot.z)
			if face.length_squared() < 0.01:
				face = Vector3.BACK
			p.sit_at(Vector3(spot.x, site.spring.y - 0.2, spot.z), atan2(-face.x, -face.z), Vector3(p.global_position.x, maxf(world.terrain.height(p.global_position.x, p.global_position.z), site.spring.y) + 0.2, p.global_position.z))
		return "E  Sit in the warm water"
	return ""


func _knock(site: IsleSite, door: Vector3) -> void:
	if site.actor.dining:
		var who_: String = IsleStories.PEOPLE[site.index].id
		var place := "the restaurant"
		for v: Dictionary in world.cafe.visits.values():
			if v.who == who_:
				place = Cafe.called(world.cafe.places.get(v.place, {}))
		if who_ in world.print_shop.out():
			place = "the print shop"
		Sfx.play("ask", -10.0)
		notice.emit(IsleNote.words(site.index, place))
		return
	Sfx.play_at("knock", door, -6.0)
	var who: String = IsleStories.PEOPLE[site.index].name
	var job: int = site.actor.schedule(Clock.now).job
	if job == 5:
		site.actor.say("I'm right here, keeping dry. Come under, there's room.")
		return
	var where: String = ["is rolling up the bedroll by the fire", "is at the work table", "has gone fishing",
		"is sitting by the fire", "is asleep by the fire. Best let them be", "", "has gone visiting", "is out walking"][job]
	notice.emit("No answer. %s %s." % [who, where])


func ladders_near(at: Vector3) -> Array:
	var out: Array = []
	for site: IsleSite in sites.values():
		for ladder: Array in site.ladders:
			var foot: Vector3 = ladder[0]
			if Vector2(at.x - foot.x, at.z - foot.z).length_squared() < 64.0:
				out.append(ladder)
	return out


func _plant_key(isle: int, i: int) -> String:
	return "%d_%d" % [isle, i]


@rpc("any_peer", "reliable", "call_local")
func _pick(isle: int, i: int) -> void:
	if not multiplayer.is_server() or not Net.active or not sites.has(isle) or i < 0 or i > 3:
		return
	var peer := Net.sender()
	var player: Player = world.players.get(peer)
	var key := _plant_key(isle, i)
	if quests.limited(peer, "pick", 240) or regrow.has(key) or not aimed(player, sites[isle].resources[i] + Vector3.UP * 0.33, 4.2, 0.72):
		return
	var item: String = IsleStories.PEOPLE[isle].crop
	_plant.rpc(isle, i, Clock.now / Clock.DAY + REGROW)
	_picked.rpc_id(peer, item)


@rpc("authority", "reliable", "call_local")
func _plant(isle: int, i: int, until: float) -> void:
	var key := _plant_key(isle, i)
	if until <= 0.0:
		regrow.erase(key)
	else:
		regrow[key] = until
	if sites.has(isle):
		sites[isle].resource_meshes[i].visible = until <= 0.0


@rpc("authority", "reliable", "call_local")
func _picked(item: String) -> void:
	world.harvest.got.emit({item: 2})


func _refresh_plants() -> void:
	for site: IsleSite in sites.values():
		for i in site.resource_meshes.size():
			site.resource_meshes[i].visible = not regrow.has(_plant_key(site.index, i))


@rpc("any_peer", "reliable", "call_local")
func _find(isle: int, key: String) -> void:
	if not multiplayer.is_server() or not Net.active or not sites.has(isle) or key.length() > 16:
		return
	var peer := Net.sender()
	var site: IsleSite = sites[isle]
	if quests.limited(peer, "clue", 400) or not site.marks.has(key) or not aimed(world.players.get(peer), site.marks[key], 4.3, 0.72):
		return
	var book := quests.book_for(peer)
	var story := _mark_for(book, site, key)
	if story.is_empty():
		return
	var words: String = CLUE_LINES[key]
	if key == "hat" and found.has(key):
		words = "The hat has been fetched. Its purple tie is still caught on the seat."
	if not found.has(key):
		_found.rpc(key)
	quests.advance(peer, book, story, words)


@rpc("authority", "reliable", "call_local")
func _found(key: String) -> void:
	found[key] = true
	_refresh_clues()
	changed.emit()


func _refresh_clues() -> void:
	var brim: IsleSite = sites.get(3)
	if brim != null and brim.lost_hat != null:
		brim.lost_hat.visible = not found.has("hat")
		brim.hat_tie.visible = found.has("hat")


func built(isle: int, kind: String) -> bool:
	if not sites.has(isle) or not Pieces.LIST.has(kind):
		return false
	var p: Vector3 = sites[isle].plot
	for entry: Base.Piece in world.base.pieces.values():
		if entry.kind == kind and p.distance_squared_to(entry.at()) <= PLOT_REACH * PLOT_REACH:
			return true
	return false


func _process(delta: float) -> void:
	if not Net.active or sites.is_empty():
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.45
	var weather := world.get_node_or_null("Weather")
	_rain = weather != null and weather.has_method("is_raining") and weather.call("is_raining") == true
	quests.refresh()
	mind_diners()
	if not multiplayer.is_server():
		return
	for key: String in regrow.keys():
		if float(regrow[key]) <= Clock.now / Clock.DAY:
			_plant.rpc(int(key.get_slice("_", 0)), int(key.get_slice("_", 1)), 0.0)
	for p: Player in world.players.values():
		var at := player_pos(p)
		var i := land.which(Vector2(at.x, at.z), true)
		if i >= 0 and at.y > -5.0:
			quests.discover(p.id, i)
	_tick_visits()


func _tick_visits() -> void:
	var part := Clock.part()
	var beds: Dictionary = {}
	var homes: Dictionary = {}
	var looked := false
	for site: IsleSite in sites.values():
		var actor := site.actor
		if part < 0.21 or part > 0.46:
			if actor.visit_peer != 0:
				_visit.rpc(site.index, 0, Vector3.INF)
			continue
		if actor.visit_peer != 0 or walks.walks.has(site.index) or actor.dining:
			continue
		var who: String = IsleStories.PEOPLE[site.index].id
		for p: Player in world.players.values():
			var book := quests.book_for(p.id)
			if not IsleBook.has_hearts(book, site.index, 10) or book.visits.has(who) or quests.day_seen(book, "talked", who):
				continue
			if not looked:
				beds = _visit_beds()
				looked = true
			if not homes.has(p.id):
				homes[p.id] = _visit_spot(p, beds)
			var home: Vector3 = homes[p.id]
			if home != Vector3.INF:
				_visit.rpc(site.index, p.id, home)
				walks.arrive(site.index, home)
				break


func _visit_beds() -> Dictionary:
	var out := {}
	for bed: Base.Piece in world.base.pieces.values():
		for key: String in ["who", "who2"]:
			if Bedding.is_bed(bed.kind) and bed.data.has(key) and not out.has(bed.data[key]):
				out[bed.data[key]] = Bedding.wake_at(bed, bed.data[key])
	return out


func _visit_spot(p: Player, beds: Dictionary) -> Vector3:
	var bed: Vector3 = beds.get(Net.name_of(p.id), Scenery.SPAWN)
	var at := player_pos(p)
	if Vector2(at.x - bed.x, at.z - bed.z).length() > 26.0:
		return Vector3.INF
	for off: Vector3 in [Vector3(3.3, 0, 3.6), Vector3(3.2, 0, 0), Vector3(0, 0, 3.2), Vector3(-3.2, 0, 0), Vector3(0, 0, -3.2)]:
		var by := bed + off
		by.y = world.base._surface_under(by)
		var foot := by + Vector3.UP * 0.08
		if absf(by.y - bed.y) < 2.1 and not world.base.is_wet(foot) and open_view(foot, foot + Vector3.UP * 1.6):
			return by
	for x: float in [-1.0, 1.0]:
		var pier := Vector3(x, Scenery.DECK, -34.5 - 4.0 * (p.id % 4))
		if pier.distance_to(at) < 27.0:
			return pier
	return Vector3.INF


func what_they_saw(isle: int, at: Vector3) -> String:
	var remark: Dictionary = IsleStories.VISIT_REMARKS[isle]
	for piece: Base.Piece in world.base.pieces.values():
		if piece.kind == remark.kind and piece.at().distance_squared_to(at) < 14.0 * 14.0:
			return remark.line
	return IsleStories.PEOPLE[isle].visit


@rpc("authority", "reliable", "call_local")
func _visit(isle: int, peer: int, at: Vector3) -> void:
	if sites.has(isle):
		sites[isle].actor.visiting = at
		sites[isle].actor.visit_peer = peer
		if peer != 0 and world.me != null and peer == world.me.id:
			notice.emit("%s has come to visit" % IsleStories.PEOPLE[isle].name)


func _post(at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var gull := IslePost.new()
	gull.set_meta("dock", at)
	add_child(gull)
