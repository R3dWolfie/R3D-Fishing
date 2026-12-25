class_name FishingContest
extends Node3D

signal said(line: String)

const TITLES := ["Biggest fish", "Most kinds", "Longest fight", "Deepest catch", "Smallest fish", "Night glow", "One lure", "Flower show"]
const ROTATION := 7               # the fishing contests take turns; the flower show is Blossom day's
const FLOWERS := 7
const ONE_FISH := [0, 2, 3, 4]   # these are about today's fish, the same one the shop wants
const LURE := "bread_bead"
const LIGHT_FISH := "nightbloom"
const REWARDS := [24, 16, 10]
const FAVORITES := [2, 0, 3, 5, 4]
const CELEBRATION := 8.0
# The board sits at the shore end of the pier, off the walking line.
const BOARD_AT := Vector3(-1.45, Scenery.DECK, -29.4)
const BOARD_YAW := PI * 0.5

var world: World
var board: Node3D
var words: Label3D
var lamps: Array[MeshInstance3D] = []
var entries := {}
var prizes := {}
var contest_day := 0
var card := {}
var recent := {}
var world_key := ""
var records := {}                # fish id -> {"name", "kg"}: the heaviest of each kind landed in this world
var _until := 0.0
var _refresh := 0.0
var _prize_due := false
var _retry := 0.0
var _wish_day := 0               # the day the board's shop line was written for


static func day_at() -> int:
	return floori(Clock.now / Clock.DAY + 1.0 - Clock.NIGHT_AT) + 1


static func event_for(day: int, in_world: World = null) -> Dictionary:
	var kind := posmod(day - 1, ROTATION)
	if Seasons.festival(day) == Seasons.SPRING:
		return {"day": day, "kind": FLOWERS, "fish": ""}
	var fish := ""
	if kind in ONE_FISH:
		var want := ShopDay.wanted(in_world, day)
		# The star fish only comes once this contest is over: that day any fish will do.
		if want >= 0 and not FishDB.get_species(want).get("festival", false):
			fish = FishDB.get_species(want).id
	elif kind == 5:
		fish = LIGHT_FISH
	return {"day": day, "kind": kind, "fish": fish}


static func subject(event: Dictionary) -> String:
	var fish: String = event.fish
	if fish != "":
		var at := FishDB.ids().find(fish)
		return FishDB.get_species(at).name if at >= 0 else ""
	if event.kind == 6:
		return Baits.LIST[LURE][0]
	if event.kind == FLOWERS:
		return "Bring one of each flower here"
	return "Any fish"


## Is that something the board could have said on that day, now or before 0.15.0? Which fish it was
## may have changed since, and a ribbon keeps its words.
static func was_title(day: int, words: String) -> bool:
	var kind := int(event_for(day).kind)
	var plain: String = TITLES[kind]
	if words == plain:
		return true
	var rest := words.trim_prefix(plain + " / ") if words.begins_with(plain + " / ") else ""
	return not rest.is_empty() and (kind == 6 and rest == Baits.LIST[LURE][0] or kind in ONE_FISH + [5] and FishDB.LIST.any(func(s: Dictionary) -> bool: return s.name == rest))


static func title(event: Dictionary) -> String:
	var name: String = TITLES[event.kind]
	return "%s / %s" % [name, subject(event)] if event.fish != "" or event.kind == 6 else name


func reset() -> void:
	contest_day = 0
	entries = {}
	prizes = {}
	card = {}
	recent = {}
	world_key = ""
	records = {}
	_until = 0.0
	_prize_due = false
	_retry = 0.0
	_refresh = 0.0
	if board != null:
		board.queue_free()
		board = null
	lamps.clear()
	set_process(false)


func begin() -> void:
	if multiplayer.is_server():
		if world_key.is_empty():
			world_key = Crypto.new().generate_random_bytes(12).hex_encode()
		_roll()
		_publish(_rank(event_for(contest_day, world), _progress()))
	if not Net.dedicated:
		board = Node3D.new()
		add_child(board)
		refresh_site()
		words = RaceLooks.notice(board, lamps)
		_draw()
	set_process(true)


func refresh_site() -> void:
	if board == null:
		return
	var at := BOARD_AT
	# An old pier may have furniture on either rail.
	for side: float in [-1.0, 1.0]:
		at.x = absf(BOARD_AT.x) * side
		if not _board_blocked(at):
			break
	if _board_blocked(at):
		at = world.scenery.shop_spot + Vector3(1.2, 0, 1.0)
		at.y = world.terrain.height(at.x, at.z)
	board.position = at
	board.rotation.y = BOARD_YAW if at.x < 0.0 else -BOARD_YAW


func _board_blocked(at: Vector3) -> bool:
	for p: Base.Piece in world.base.pieces.values():
		var gap := p.at() - at
		if Vector2(gap.x, gap.z).length_squared() >= 1.65 ** 2 or gap.y < -0.65 or gap.y > 2.75:
			continue
		if Pieces.role(p.kind) != "floor" or gap.y > 0.35:
			return true
	for piece: Array in world.base.strangers:
		var old: Vector3 = piece[4]
		if old == Vector3.ZERO:
			old = Pieces.center(piece[2])
		if old.distance_to(at) < 1.65:
			return true
	return false


static func token(peer: int) -> String:
	return Save.token.sha256_text() if peer == 1 else str(Net.people.get(peer, {}).get("token", ""))


## others: what the ones weigh that came along on the same line. The best of them all counts.
func record(peer: int, species: int, weight: float, depth: float, fight: float, bait: int, hooked_at: float, hooked_day: int, others := PackedFloat32Array()) -> void:
	if not multiplayer.is_server():
		return
	_roll()
	var event := event_for(contest_day, world)
	var spec := FishDB.get_species(species)
	var id := token(peer)
	if id.is_empty():
		return
	var lightest := weight
	for one: float in others:
		weight = maxf(weight, one)
		lightest = minf(lightest, one)
	_note_record(peer, str(spec.id), weight)
	if event.kind == 4:
		weight = lightest
	var entry := note_hook(peer)
	var score := weight
	var fish: String = spec.id
	if event.fish != "" and fish != event.fish:
		return
	match event.kind:
		1:
			entry.kinds[fish] = true
			score = entry.kinds.size()
		2:
			score = fight
		3:
			score = depth
		4:
			score = -weight
		5:
			if hooked_at <= Clock.NIGHT_AT or hooked_day != contest_day:
				return
		6:
			if Baits.item(bait) != LURE:
				return
		FLOWERS:
			return
	if score <= float(entry.score):
		return
	entry.score = score
	entry.weight = weight
	var top := _rank(event, _progress())
	_publish(top)
	for i in mini(top.size(), 3):
		if top[i].id == id:
			_note.rpc_id(peer, "Place %d on the fishing board by the pier" % (i + 1))
			break


## Blossom day: a flower for the show, one of each kind. True when it was new.
func enter_flower(peer: int, item: String) -> bool:
	if not multiplayer.is_server():
		return false
	_roll()
	var event := event_for(contest_day, world)
	var entry := note_hook(peer)
	if event.kind != FLOWERS or entry.is_empty() or entry.kinds.has(item):
		return false
	entry.kinds[item] = true
	entry.score = float(entry.kinds.size())
	_publish(_rank(event, _progress()))
	return true


func note_hook(peer: int) -> Dictionary:
	_roll()
	var id := token(peer)
	if id.is_empty():
		return {}
	return entries.get_or_add(id, {"name": Net.name_of(peer).left(16), "score": -INF, "weight": 0.0, "kinds": {}})


func _progress() -> float:
	return fposmod(Clock.now / Clock.DAY + 1.0 - Clock.NIGHT_AT, 1.0)


func _roll() -> void:
	var today := day_at()
	if contest_day == today:
		return
	if contest_day > 0:
		_award()
	entries = {}
	contest_day = today
	_publish(_rank(event_for(today, world), _progress()))


func _rank(event: Dictionary, progress: float) -> Array:
	var list: Array = []
	for id: String in entries:
		var entry: Dictionary = entries[id]
		if is_finite(float(entry.score)):
			list.append({"id": id, "name": entry.name, "score": entry.score, "weight": entry.weight})
	for i in IsleStories.PEOPLE.size():
		var entry := islander(event, progress, i)
		if not entry.is_empty():
			list.append(entry)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.id < b.id if a.score == b.score else a.score > b.score)
	return list


static func islander(event: Dictionary, progress: float, i: int) -> Dictionary:
	var night: bool = event.kind == 5
	var clock := minf(progress * 2.8, 1.0) if night else maxf(0.0, (progress - 0.34) / 0.66)
	var slots := floori(clock * 5.0 - i * 0.15)
	if slots < 1:
		return {}
	var person: Dictionary = IsleStories.PEOPLE[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(event.day, event.kind, i))
	var best := -INF
	var weight := 0.0
	var strength := 0.14 if FAVORITES[i] == event.kind or (i == 4 and event.kind == 1) else 0.0
	var fish := Vector2(0.32, 3.5)
	var spec: Dictionary = FishDB.get_species(FishDB.ids().find(event.fish)) if not str(event.fish).is_empty() else {}
	if not spec.is_empty():
		fish = spec.weight
	elif event.kind == 6:
		fish = Vector2(0.1, 2.2)
	for slot in slots:
		var luck := clampf(rng.randf_range(0.12, 0.72) + strength, 0.0, 0.9)
		var kilos := snappedf(lerpf(fish.x, fish.y, luck), 0.01)
		var score := kilos
		match event.kind:
			1: score = mini(slot + 1, 3 + i % 2 + int(strength > 0.0))
			FLOWERS:
				score = mini(slot + 1, 2 + i % 3)
				kilos = 0.0
			# As long as such a fish holds out, and as deep as it lives.
			2: score = snappedf(7.0 + luck * 23.0 if spec.is_empty() else 4.0 + luck * (9.0 + 12.0 * float(spec.strength)), 0.1)
			3: score = snappedf(2.0 + luck * 11.0 if spec.is_empty() else float(spec.depth.x) + luck * minf(11.0, 0.8 * (spec.depth.y - spec.depth.x)), 0.1)
			4:
				kilos = snappedf(lerpf(0.12, 0.5, 1.0 - luck) if spec.is_empty() else lerpf(fish.x, fish.y, 0.03 + 0.35 * (1.0 - luck)), 0.01)
				score = -kilos
		if score > best:
			best = score
			weight = kilos
	return {"id": person.id, "name": person.name, "score": best, "weight": weight}


static func result(kind: int, row: Dictionary) -> String:
	match kind:
		1: return "%d %s  %s" % [row.score, "kind" if int(row.score) == 1 else "kinds", Hud.kilos(row.weight)]
		FLOWERS: return "%d %s" % [row.score, "kind" if int(row.score) == 1 else "kinds"]
		2: return "%.1f s  %s" % [row.score, Hud.kilos(row.weight)]
		3: return "%.1f m  %s" % [row.score, Hud.kilos(row.weight)]
	return Hud.kilos(row.weight)


func _award() -> void:
	var event := event_for(contest_day, world)
	var list := _rank(event, 1.0)
	var places := {}
	for i in mini(list.size(), 3):
		places[list[i].id] = i
	for id: String in entries:
		var rank: int = places.get(id, -1)
		var ledger: Dictionary = prizes.get_or_add(id, {"count": 0, "cash": 0, "ribbons": []})
		ledger.count += 1
		ledger.cash += REWARDS[rank] if rank >= 0 else 3
		if rank >= 0:
			ledger.ribbons.append([ledger.count, rank, contest_day, title(event)])
	recent = event
	recent["top"] = _public_rows(list)
	recent["below"] = _below(list)
	recent["lantern_at"] = Clock.now
	_until = CELEBRATION
	_prize_due = true
	_retry = 0.0


func deliver(peer: int) -> void:
	if _prize_due:
		return
	var ledger: Dictionary = prizes.get(token(peer), {})
	if not ledger.is_empty():
		_prize.rpc_id(peer, world_key, ledger.count, ledger.cash, ledger.ribbons)


@rpc("authority", "reliable", "call_local")
func _prize(key: String, count: int, cash: int, ribbons: Array) -> void:
	var old: Array = Save.contest_receipts.get(key, [0, 0])
	if count <= int(old[0]) or cash < int(old[1]):
		return
	var gift := cash - int(old[1])
	Save.money += gift
	for ribbon: Array in ribbons:
		if int(ribbon[0]) <= int(old[0]):
			continue
		var item: String = RacePieces.RIBBONS[int(ribbon[1])]
		var tags: Array = Save.contest_ribbons.get_or_add(item, [])
		tags.append("Day %d\n%s" % [ribbon[2], ribbon[3]])
		Save.give({item: 1})
		Save.tally["ribbons"] = float(Save.tally.get("ribbons", 0)) + 1      # kept after the ribbon is hung up
	Save.contest_receipts[key] = [count, cash]
	Save.store()
	said.emit("$%d from the fishing board" % gift)


## Host: a heavier fish of its kind than anyone has landed here before.
func _note_record(peer: int, fish: String, weight: float) -> void:
	var old: Dictionary = records.get(fish, {})
	if not is_finite(weight) or weight <= float(old.get("kg", 0.0)):
		return
	var who := Net.name_of(peer).left(16)
	records[fish] = {"name": who, "kg": snappedf(weight, 0.01)}
	if old.is_empty():
		return                  # the first of a kind is a record by itself, no need to say
	var spec := FishDB.get_species(FishDB.ids().find(fish))
	var big: bool = weight >= lerpf(spec.weight.x, spec.weight.y, 0.75)
	if old.get("name", "") == who or not big:
		# Early records fall often; only a really big one is worth telling everybody.
		_note.rpc_id(peer, "A new bay record: %s, %s" % [spec.name, Hud.kilos(weight)])
		return
	_note.rpc("%s set a bay record: %s, %s" % [who, spec.name, Hud.kilos(weight)])


## The record for a kind of fish from the board, or {}.
func record_for(fish: String) -> Dictionary:
	var all: Variant = card.get("records", records)
	return all.get(fish, {}) if all is Dictionary else {}


static func tidy_records(raw: Variant) -> Dictionary:
	var out := {}
	if raw is not Dictionary:
		return out
	for fish: Variant in raw.keys().slice(0, 128):
		var row: Variant = raw[fish]
		# Kinds from a mod that's off today stay, so the record is there when it's back.
		if fish is String and fish.length() <= 64 and row is Dictionary and row.get("name") is String and (row.get("kg") is float or row.get("kg") is int) and is_finite(float(row.kg)):
			out[fish] = {"name": str(row.name).left(16), "kg": float(row.kg)}
	return out


static func _public_rows(list: Array) -> Array:
	return list.slice(0, 3).map(func(row: Dictionary) -> Dictionary:
		return {"name": row.name, "score": row.score, "weight": row.weight})


## Players who aren't among the three, so that everybody finds their own line on the board.
func _below(list: Array) -> Array:
	var rows := []
	for i in range(3, list.size()):
		if entries.has(list[i].id):
			rows.append({"place": i + 1, "name": list[i].name, "score": list[i].score, "weight": list[i].weight})
	return rows


func _publish(top: Array) -> void:
	var update := event_for(contest_day, world)
	update["top"] = _public_rows(top)
	update["below"] = _below(top)
	update["records"] = records.duplicate(true)          # a copy, so a new record shows as a change; older guests read past it
	if update != card:
		_board.rpc(update, recent, _until)


func send_to(peer: int) -> void:
	_board.rpc_id(peer, card, recent, _until)
	deliver(peer)


@rpc("authority", "reliable", "call_local")
func _board(update: Dictionary, prize: Dictionary, seconds: float) -> void:
	card = update
	recent = prize
	_until = seconds
	_draw()


@rpc("authority", "reliable", "call_local")
func _note(line: String) -> void:
	said.emit(line)


## The last line: this is the fish everybody asks for today, or which one is. The contest begins at
## sunset, so in the evening it's already about tomorrow's.
static func about_fish(in_world: World, event: Dictionary) -> String:
	var want := ShopDay.wanted(in_world, event.day)
	if want < 0:
		return "Day %d" % event.day
	var when := "today's" if event.day <= Clock.day() else "tomorrow's"
	if event.fish == FishDB.get_species(want).id:
		return "That's %s fish" % when
	return "%s: %s" % [when[0].to_upper() + when.substr(1) + " fish", FishDB.get_species(want).name]


func _draw() -> void:
	if board == null or card.is_empty():
		return
	var showing := recent if not recent.is_empty() and _until > 0.0 else card
	var lines := PackedStringArray([TITLES[showing.kind], subject(showing)])
	for i in showing.top.size():
		var row: Dictionary = showing.top[i]
		lines.append("%d  %s  %s" % [i + 1, str(row.name).left(16), result(showing.kind, row)])
	for row: Dictionary in showing.get("below", []):
		if row.name == Net.name_of(multiplayer.get_unique_id()):
			lines.append("%d  You  %s" % [row.place, result(showing.kind, row)])
			break
	if showing.top.is_empty():
		lines.append("Waiting for the first catch")
	lines.append("Sunset prizes" if showing == recent else about_fish(world, showing))
	words.text = "\n".join(lines)
	RaceLooks.fit_lines(words, 1.74, 31)


func _process(delta: float) -> void:
	if board != null and _wish_day != Clock.day():
		_wish_day = Clock.day()
		_draw()                 # the shop's wish turns over in the morning
	var was := _until
	if recent.has("lantern_at"):
		_until = clampf(CELEBRATION - (Clock.now - float(recent.lantern_at)), 0.0, CELEBRATION)
	else:
		_until = maxf(0.0, _until - delta)
	if was > 0.0 and _until <= 0.0:
		recent = {}
		_draw()
	if board != null and (_until > 0.0 or was > 0.0):
		board.get_node("Ribbons").visible = _until > 0.0 and _until < 5.0
		for i in lamps.size():
			lamps[i].visible = _until > 0.0 and (int((CELEBRATION - _until) * 8.0) % lamps.size() == i or _until < 4.8)
	if not Net.active or not multiplayer.is_server():
		return
	_roll()
	_retry -= delta
	if _prize_due and _retry <= 0.0:
		_retry = 2.0
		if world.save_world():
			_prize_due = false
			for peer: int in world.players:
				deliver(peer)
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 2.0
		_publish(_rank(event_for(contest_day, world), _progress()))


func save_state() -> Dictionary:
	return {"key": world_key, "day": contest_day, "entries": entries, "prizes": prizes, "records": records}


func load_state(data: Dictionary) -> void:
	world_key = data.get("key", "")
	contest_day = data.get("day", 0)
	entries = data.get("entries", {})
	prizes = data.get("prizes", {})
	records = tidy_records(data.get("records", {}))
