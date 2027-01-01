class_name CafeParty
extends Node3D
## Somebody books ahead: a birthday, a wedding, a crew home from sea. A regular or a neighbour asks
## at the sign, there are a few days to stock up, and then one big evening with a boat full of
## people, garlands, a toast, something that goes wrong by itself, a song and a picture. There's
## never more than one, nothing in it can fail, and a missed day moves it to the next evening.
##
##   now    the one party there is: {who, tale, kind, title, place, size, mains, day, stage, by, ...}
##   run    tonight, on the host: {step, since, ...}. Not saved: after a restart they come again
##   shown  what everybody knows about it, for the sign and for drawing

const FIRST := 5                        # good evenings before anybody asks
const BUSY := 4                         # guests that make an evening
const REST := 6                         # days between a party and the next question
const LATER := 5                        # days after "another time"
const LEAST := 4
const SIZES := [6, 8]
const ASK_FROM := 0.10                  # share of the day: somebody may come to ask between these
const ASK_TO := 0.46
const CLEAR := 0.37                     # no other guests from here on, on the day itself
const BEGIN := 0.42
const TOO_LATE := 0.55
const HOME := 0.765                     # everybody is on the way home by now, whatever is left
const NEAR := 60.0
const REACH := 4.6
const MAINS := 105.0                    # seconds: who has nothing by then takes bread
const TREAT := 40.0
const EXTRA := 0.80                     # what they leave on top, as a share of what they asked for
const SWEETS := ["cake", "pie"]
const MUSIC_BOX := "music_box"
const ASKERS := 1.25                    # metres in front of the sign

## People who only come to parties. The same rows as CafePeople.TRAVELLERS.
const FOLK := {
	"ottilie": {"animal": "dog", "fur": 7, "mark": 33, "voice": 1, "body": "ball", "wear": {"hat": ["flower_crown", 9], "face": ["round_glasses", 10], "neck": ["shell_necklace", 7], "bottom": ["long_skirt", 26]}, "tags": ["sweet", "soup"], "best": "honey_custard", "table": "company"},
	"leo": {"animal": "lion", "fur": 35, "mark": 23, "voice": -1, "body": "slim", "wear": {"top": ["suit", 6], "neck": ["bow_tie", 1]}, "tags": ["sweet", "baked"], "best": "bake:honey_cake", "table": "company"},
	"nan": {"animal": "sheep", "fur": 7, "mark": 18, "voice": 2, "body": "chubby", "wear": {"hat": ["flower_crown", 7], "bottom": ["long_skirt", 7], "neck": ["heart_choker", 9]}, "tags": ["sweet", "garden"], "best": "bake:honey_cake", "table": "company"},
	"ada": {"animal": "fox", "fur": 20, "mark": 23, "voice": 2, "body": "chubby", "wear": {"hat": ["flower_crown", 7], "bottom": ["long_skirt", 7]}, "tags": ["sweet", "shell"], "best": "bake:honey_cake", "table": "company"},
	"bo": {"animal": "otter", "fur": 0, "mark": 23, "voice": -1, "body": "rounder", "wear": {"top": ["suit", 13], "hat": ["cap", 13]}, "tags": ["sweet", "fish"], "best": "bake:honey_cake", "table": "company"},
	"stig": {"animal": "wolf", "fur": 24, "mark": 7, "voice": -3, "body": "rounder", "wear": {"hat": ["beanie", 1], "top": ["raincoat", 10]}, "tags": ["fried", "soup"], "best": "crab_cakes", "table": "company"},
	"tove": {"animal": "cat", "fur": 33, "mark": 7, "voice": 1, "body": "normal", "wear": {"hat": ["cap", 13], "top": ["sailor_top", 13]}, "tags": ["baked", "garden"], "best": "bake:fish_pie", "table": "company"},
	"rut": {"animal": "rabbit", "fur": 5, "mark": 7, "voice": 3, "body": "chubby", "wear": {"hat": ["beanie", 14], "top": ["sailor_top", 1]}, "tags": ["garden", "sweet"], "best": "honey_carrots", "table": "company"},
	"olle": {"animal": "coyote", "fur": 22, "mark": 23, "voice": -1, "body": "ball", "wear": {"hat": ["bucket_hat", 10], "top": ["raincoat", 13]}, "tags": ["fried", "baked"], "best": "corn_fritters", "table": "company"},
}

var cafe: Cafe
var good := 0
var rest := 0
var held := 0                           # parties so far
var asked_for: Array = []               # whose turn it has been
var now := {}
var run := {}
var shown := {}
var _later: Array = []                  # [when, visit id, words]
var _slow := 0.0
var _look := 0.0
var _room := {}                         # what's drawn: {place, layout, root, strings}
var _props := {}                        # visit id -> {cup, extra}
var _humming := false
var _words := ""
var _words_at := 0
var _tuned := 0                         # the record player we put on, to lift the needle again


func reset() -> void:
	good = 0
	rest = 0
	held = 0
	asked_for = []
	now = {}
	run = {}
	shown = {}
	_later.clear()
	_tuned = 0
	_undress()
	for id: int in _props.keys():
		forget(id)


# ------------------------------------------------------------------ what it needs: one place for it

## What the party at this restaurant still lacks: finished plates, what has to be cooked from,
## a treat, and chairs. The sign says it in one line, and the wanted board can ask for `things`.
## `mine` counts the pack of whoever looks at the sign, on their own computer.
func needs(id: int, mine := false) -> Dictionary:
	var out := {"dishes": {}, "things": {}, "treat": false, "seats": 0}
	var party: Dictionary = shown if not shown.is_empty() else now
	var s := cafe.site(id)
	if s == null or party.is_empty() or int(party.get("place", 0)) != id or not party.get("stage", "") in ["booked", "on"]:
		return out
	var stock := {}
	for box: Base.Piece in cafe.world.base.pieces.values():
		if Base.is_store(box.kind) and cafe.place_of(box) == id:
			for item: String in box.data.get("items", {}):
				stock[item] = int(stock.get(item, 0)) + int(box.data.items[item])
	if mine:
		for item: String in Save.pack:
			stock[item] = int(stock.get(item, 0)) + int(Save.pack[item])
		for fish: Dictionary in Save.bag:
			var kind := "catch:" + str(FishDB.get_species(int(fish.species)).get("id", ""))
			stock[kind] = int(stock.get(kind, 0)) + 1
	var plates := {}
	var treats := 0
	var rows: Array = []
	for item: String in stock:
		rows.append([item, int(stock[item])])
	if s.counter != null:
		for row: Dictionary in s.counter.data.get("hot", []):
			if int(row.get("n", 0)) > 0:
				rows.append([row.item, int(row.n)])
	for p: Base.Piece in s.tables:
		if CafeBelt.is_one(p) or SushiTrain.is_one(p):
			for row: Dictionary in (CafeBelt.ride(p) if CafeBelt.is_one(p) else SushiTrain.ride(p)):
				if CafeBelt.full(row):
					rows.append([row.item, 1])
	for row: Array in rows:
		var dish := CafeMenu.key_of(row[0])
		if dish.is_empty():
			continue
		var n: int = int(row[1]) * int(CafePass.portions(row[0])[1])
		plates[dish] = int(plates.get(dish, 0)) + n
		if is_treat(dish) and not dish in party.mains:
			treats += n
	for i in party.mains.size():
		var dish: String = party.mains[i]
		var want := ceili(int(party.size) / float(party.mains.size())) if i == 0 else int(party.size) / int(party.mains.size())
		var lack := want - int(plates.get(dish, 0))
		if lack <= 0:
			continue
		out.dishes[dish] = lack
		for need: String in CafeMenu.needs(dish):
			if need in ["soup", "bake:bread_loaf"]:
				continue
			var raw := need if need in [Baking.ANY_FISH, "fish:any"] else Cookbook.pack_id(need)
			out.things[raw] = int(out.things.get(raw, 0)) + ceili(lack / float(_makes(dish)))
	for raw: String in out.things.keys():
		out.things[raw] = int(out.things[raw]) - _have(raw, stock)
		if int(out.things[raw]) <= 0:
			out.things.erase(raw)
	out.treat = treats < mini(int(party.size), Baking.SLICES)
	out.seats = maxi(0, int(party.size) - s.places.size())
	return out


## Plates from one go at the stove.
static func _makes(dish: String) -> int:
	if dish.begins_with("bake:"):
		return Baking.TRAY if Baking.BAKES[dish.trim_prefix("bake:")].tin == "tray" else Baking.SLICES
	if OwnDish.is_key(dish):
		return OwnDish.TARTS if OwnDish.vessel(dish) == "oven" else 1
	return CafePass.chilled_count(dish) if CafeMenu.vessel(dish) == "slab" else 1


## Takes what it counts out of `stock`, so one crab isn't two crabs.
static func _have(raw: String, stock: Dictionary) -> int:
	if raw in [Baking.ANY_FISH, "fish:any"]:
		var fish := 0
		for item: String in stock:
			if item.begins_with("catch:") or item.begins_with("fish:") and item != "fish:any":
				fish += int(stock[item])
		return fish
	if raw == Honey.PLAIN:
		return Honey.count(raw, func(id: String) -> int: return int(stock.get(id, 0)))
	var cut := Cookbook.chopped(raw)
	return int(stock.get(raw, 0)) + (int(stock.get(cut, 0)) if cut != raw else 0)


## A cake, a pie, anything sweet from the oven, or a dish somebody here thought of.
static func is_treat(dish: String) -> bool:
	if dish.begins_with("bake:"):
		return "sweet" in CafeMenu.tags(dish) or Baking.BAKES[dish.trim_prefix("bake:")].tin in SWEETS and not "fish" in CafeMenu.tags(dish)
	return OwnDish.is_key(dish)


## The same in one line. "" when there's no party here.
func missing(id: int, mine := false) -> String:
	var words := _lacking(id, mine)
	return "" if words.is_empty() else (CafeTales.READY if words[0].is_empty() else CafeTales.SHORT % words[0])


## The same as a list in one text, "" when it's all here. An empty array when no party is booked.
func _lacking(id: int, mine: bool, most := 9) -> PackedStringArray:
	if shown.is_empty() or int(shown.get("place", 0)) != id or shown.get("stage", "") != "booked":
		return []
	var lack := needs(id, mine)
	var words := PackedStringArray()
	for item: String in lack.things:
		var called := "any fish" if item in [Baking.ANY_FISH, "fish:any"] else (Items.name_of(item) if item.begins_with("fish:") else Cookbook.name_of(item)).to_lower()
		words.append(called + (" x%d" % lack.things[item] if int(lack.things[item]) > 1 else ""))
	var more := words.size() > 3
	words = words.slice(0, 3)
	if lack.treat:
		words.append(CafeTales.A_CAKE)
	if int(lack.seats) > 0:
		words.append("%d chair%s" % [lack.seats, "" if int(lack.seats) == 1 else "s"])
	if more:
		words.append(CafeTales.MORE)
	if words.size() > most:
		words = words.slice(0, most)
		words.append(CafeTales.MORE)
	return ["" if words.is_empty() else _listed(words)]


static func _listed(words: PackedStringArray) -> String:
	return words[0] if words.size() == 1 else ", ".join(words.slice(0, -1)) + " and " + words[-1]


func _dishes(party: Dictionary) -> String:
	var words := PackedStringArray()
	for dish: String in party.mains:
		words.append(Cafe.dish_name(cafe.places.get(party.place, {}), dish).to_lower())
	words.append(CafeTales.A_TREAT)
	return _listed(words)


# ------------------------------------------------------------------ the host: somebody asks

## The day is added up: was it a good one?
func added_up(rec: Dictionary) -> void:
	var t: Dictionary = rec.today
	if int(t.guests) >= BUSY and float(t.hearts) / int(t.guests) >= 3.0:
		good += 1


func on(id: int) -> bool:
	return now.get("stage", "") == "on" and int(now.place) == id


## No other guests set out while everybody gets ready, and none until it's over.
func holds(id: int) -> bool:
	if on(id):
		return true
	return now.get("stage", "") == "booked" and int(now.place) == id and int(now.day) == Clock.day() and Clock.part() > CLEAR and Clock.part() < TOO_LATE \
		and cafe.site(id) != null and cafe.rider_near(CafeBelt.out(cafe.site(id), cafe.site(id).sign_piece.pos), NEAR)


func tick(delta: float) -> void:
	for i in range(_later.size() - 1, -1, -1):
		var line: Array = _later[i]
		if Clock.now >= float(line[0]):
			_later.remove_at(i)
			var v: Dictionary = cafe.visits.get(line[1], {})
			if not v.is_empty():
				cafe._says.rpc(v.id, v.home, line[2])
	match String(now.get("stage", "")):
		"on":
			_evening()
		"booked":
			_slow -= delta
			if _slow <= 0.0:
				_slow = 1.0
				_wait_for_it()
		"asking":
			if not cafe.visits.has(int(now.get("visit", 0))):
				_nobody_asks(1)
		_:
			_slow -= delta
			if _slow <= 0.0:
				_slow = 2.0
				_maybe_ask()


func _say(v: Dictionary, words: String, after := 0.0) -> void:
	if v.is_empty():
		return
	if after <= 0.0:
		cafe._says.rpc(v.id, v.home, words)
	else:
		_later.append([Clock.now + after, v.id, words])


func _tell() -> void:
	_all.rpc(public())


## To whoever is around, and to whoever runs the place.
func _news(id: int, words: String, reach := 40.0) -> void:
	var s := cafe.site(id)
	var rec: Dictionary = cafe.places.get(id, {})
	for peer: int in cafe.world.players:
		if s != null and cafe.world.isles.player_pos(cafe.world.players[peer]).distance_to(CafeBelt.out(s, s.sign_piece.pos)) < reach or rec.get("owner", "?") == Cafe.key_of(peer):
			cafe._tell_all.rpc_id(peer, words)


func _nobody_asks(days: int) -> void:
	now = {}
	rest = Clock.day() + days
	_tell()


## Is this a place for a party at all? A big boat has to come alongside and everybody has to fit in
## one room, so not aboard a ship, whose signs have numbers below zero.
static func fits(id: int) -> bool:
	return id > 0


func _maybe_ask() -> void:
	if good < FIRST or Clock.day() < rest or Clock.part() < ASK_FROM or Clock.part() > ASK_TO:
		return
	for id: int in cafe.places:
		var rec: Dictionary = cafe.places[id]
		var s := cafe.site(id)
		if not fits(id) or not rec.open or s == null or rec.menu.is_empty() or s.places.size() < LEAST or not cafe.rider_near(CafeBelt.out(s, s.sign_piece.pos), 34.0):
			continue
		var tale := _whose_turn()
		if not tale.is_empty() and _send_asker(id, s, rec, tale):
			return
	rest = Clock.day() if rest == 0 else rest


## The regulars people know here come first, then a neighbour from further along the coast.
func _whose_turn() -> Array:
	var busy := {}
	for v: Dictionary in cafe.visits.values():
		busy[v.who] = true
	for home: Dictionary in cafe.world.neighbours.homes.values():
		busy[home.who] = true
	if not cafe.world.neighbours.visits.visit.is_empty():
		busy[cafe.world.neighbours.visits.visit.who] = true
	var able: Array = []
	for tale: String in CafeTales.PARTIES:
		if CafeRegulars.one_of(tale):
			if not busy.has(tale) and int(cafe.regulars.book.get(tale, {}).get("good", 0)) >= 2:
				able.append([asked_for.count(tale) * 10 + asked_for.rfind(tale), tale, tale])
		else:
			var who := CafePeople.NEIGHBOURS.keys().filter(func(one: String) -> bool: return not busy.has(one))
			if not who.is_empty():
				able.append([asked_for.count(tale) * 10 + asked_for.rfind(tale) + 5, tale, who[randi() % who.size()]])
	able.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return able[0].slice(1) if not able.is_empty() else []


func _send_asker(id: int, s: CafeSite, rec: Dictionary, tale: Array) -> bool:
	var way := cafe.guests._pick_way(s, s.places[0])
	if way.is_empty():
		return false
	var row: Dictionary = CafeTales.PARTIES[tale[0]]
	var who: String = tale[1]
	var size := clampi(s.places.size(), SIZES[0], SIZES[1])
	var title: String = row["for"] % CafePeople.name_of(who) if row["for"].contains("%s") else row["for"]
	var v := cafe.guests._new_visit(id, who, {"key": ""})
	v.way = way
	v["asks"] = true
	now = {"who": who, "tale": tale[0], "kind": row.kind, "title": title, "place": id, "size": size, "mains": _pick_mains(rec, who), "day": Clock.day() + (3 if held == 0 else 2 + randi() % 2), "stage": "asking", "visit": v.id, "by": {}, "moved": false}
	if way.kind == "foot":
		if not _to_sign(v, s, way.land):
			cafe.guests._drop(v)
			_nobody_asks(1)
			return false
	else:
		cafe.guests._go(v, "rowing", CafeGuests._row(way.sea, way.dock))
	_tell()
	return true


## Two dishes from the board: what they like themselves, and one more that isn't a treat already.
func _pick_mains(rec: Dictionary, who: String) -> Array:
	var able: Array = rec.menu.map(func(line: Dictionary) -> String: return line.dish)
	var plain := able.filter(func(dish: String) -> bool: return not is_treat(dish))
	if plain.is_empty():
		plain = able
	plain.shuffle()
	var best: String = CafePeople.taste(who).best
	plain.sort_custom(func(a: String, b: String) -> bool: return int(a == best) > int(b == best))
	return plain.slice(0, 2)


func _to_sign(v: Dictionary, s: CafeSite, from: Vector3) -> bool:
	if s == null:
		return false
	for along: float in [0.0, 0.7, -0.7]:
		var goal := s.before(s.sign_piece, ASKERS, along)
		if not goal.is_finite():
			continue
		var trail := cafe.world.neighbours.walk.route(from, goal)
		if not trail.is_empty():
			var out := (Vector3.BACK).rotated(Vector3.UP, s.sign_piece.yaw)
			cafe.guests._go(v, "walking", cafe.guests._with_way(v, trail, NeighbourPose.WAIT, 0, out))
			return true
	return false


## One step of somebody who came to ask, or who came to the party. True when it was ours to do.
func steps(v: Dictionary, s: CafeSite, done: bool, at: Vector3, delta: float) -> bool:
	if v.has("asks"):
		return _asker(v, s, done, at)
	return v.has("party") and _guest(v, s, done, at, delta)


func _asker(v: Dictionary, s: CafeSite, done: bool, at: Vector3) -> bool:
	match String(v.phase):
		"rowing":
			if done and not _to_sign(v, s, v.way.land):
				_nobody_asks(1)
				cafe.guests._leave(v, at)
			return true
		"walking":
			if done:
				cafe.guests._go(v, "asking")
				var lines: Array = CafeTales.PARTIES[now.tale].ask if now.has("tale") else []
				for i in lines.size():
					_say(v, lines[i], 0.6 + i * CafeRegulars.LINE)
			return true
		"asking":
			if now.get("stage", "") != "asking" or int(now.get("visit", 0)) != v.id:
				if v.t > float(v.get("bye", 0.0)):
					cafe.guests._leave(v, at)
			elif Clock.part() > ASK_TO + 0.16 or not cafe.places.get(v.place, {}).get("open", false):
				_say(v, CafeTales.NOBODY)
				_nobody_asks(1)
				v["bye"] = v.t + 3.2
			elif v.t > float(v.get("again", 26.0)) and cafe.rider_near(CafeBelt.out(s, at), 7.0):
				# Whoever comes by later hears what it's about too.
				v["again"] = v.t + 30.0
				for i in 2:
					_say(v, CafeTales.PARTIES[now.tale].ask[i], i * CafeRegulars.LINE)
			return true
	return false


@rpc("any_peer", "reliable", "call_local")
func _answer(yes: bool) -> void:
	if not multiplayer.is_server() or not Net.active or now.get("stage", "") != "asking":
		return
	var peer := Net.sender()
	var who: Player = cafe.world.players.get(peer)
	var s := cafe.site(now.place)
	var v: Dictionary = cafe.visits.get(int(now.visit), {})
	if who == null or who.frozen or who.asleep or s == null or v.get("phase", "") != "asking":
		return
	if not cafe._by(who, CafeBelt.out(s, s.sign_piece.pos) + Vector3.UP * 1.3, REACH + 1.2) and not cafe._by(who, CafeBelt.out(s, cafe.guests.head_of(v)), REACH + 1.2):
		return
	_later = _later.filter(func(line: Array) -> bool: return line[1] != v.id)
	v["bye"] = v.t + 3.4
	if not yes:
		_say(v, CafeTales.NO[held % CafeTales.NO.size()])
		asked_for.append(now.tale)
		_nobody_asks(LATER)
		return
	_say(v, CafeTales.PARTIES[now.tale].yes)
	asked_for.append(now.tale)
	now.stage = "booked"
	now.erase("visit")
	_tell()
	_news(now.place, CafeTales.BOOKED % [now.title, CafeTales.days(now.day - Clock.day())])


# ------------------------------------------------------------------ the host: the day itself

func _wait_for_it() -> void:
	if not cafe.places.has(now.place):
		# The sign is down. When one is up again, that's where they go.
		var able := cafe.places.keys().filter(fits)
		if int(now.place) != 0 or not able.is_empty():
			now.place = able[0] if not able.is_empty() else 0
			_tell()
	var today := Clock.day()
	var part := Clock.part()
	if today == int(now.day) and part > 0.04 and part < BEGIN and int(now.get("said", 0)) != today and cafe.places.has(now.place):
		now["said"] = today
		_news(now.place, CafeTales.TODAY % now.title + "\n" + missing(now.place), NEAR)
	if today > int(now.day) or today == int(now.day) and part > TOO_LATE:
		now.day = today + int(part > TOO_LATE)
		if not now.moved and cafe.places.has(now.place):
			_news(now.place, CafeTales.MOVED % CafeTales.inside(now.title), NEAR)
		now.moved = true
		_tell()
		return
	if today != int(now.day) or part < BEGIN or not cafe.places.has(now.place):
		return
	var rec: Dictionary = cafe.places[now.place]
	var s := cafe.site(now.place)
	if s == null or not rec.open or not s.missing(rec.menu).is_empty() or not cafe.rider_near(CafeBelt.out(s, s.sign_piece.pos), NEAR):
		return
	var free := cafe.guests._free_places(now.place, s)
	if free.size() >= int(now.size) or part > BEGIN + 0.05 and free.size() >= LEAST:
		_begin(rec, s, free)


## Together: the table with the most room first, then the next one.
func _seats(s: CafeSite, free: Array, size: int) -> Array:
	var by := {}
	for row: Dictionary in free:
		if cafe.guests._reachable(row, s):
			by.get_or_add(row.table, []).append(row)
	var tables := by.keys()
	tables.sort_custom(func(a: int, b: int) -> bool: return by[a].size() > by[b].size())
	var first: Vector3 = by[tables[0]][0].plate if not tables.is_empty() else Vector3.ZERO
	if tables.size() > 1:
		var rest_ := tables.slice(1)
		rest_.sort_custom(func(a: int, b: int) -> bool: return first.distance_squared_to(by[a][0].plate) < first.distance_squared_to(by[b][0].plate))
		tables = [tables[0]] + rest_
	var out: Array = []
	for table: int in tables:
		for row: Dictionary in by[table]:
			if out.size() < size:
				out.append(row)
	return out


func _company(size: int) -> Array:
	var here := {now.who: true}
	for v: Dictionary in cafe.visits.values():
		here[v.who] = true
	for home: Dictionary in cafe.world.neighbours.homes.values():
		here[home.who] = true
	var out: Array = [now.who]
	for who: String in CafeTales.PARTIES[now.tale].folk:
		if out.size() < size and not here.has(who):
			here[who] = true
			out.append(who)
	var known := CafeRegulars.ORDER.filter(func(who: String) -> bool: return int(cafe.regulars.book.get(who, {}).get("good", 0)) > 0)
	var others := CafePeople.everyone().filter(func(who: String) -> bool: return not CafeRegulars.one_of(who))
	known.shuffle()
	others.shuffle()
	for who: String in known + others:
		if out.size() < size and not here.has(who):
			here[who] = true
			out.append(who)
	return out


func _begin(rec: Dictionary, s: CafeSite, free: Array) -> void:
	var seats := _seats(s, free, int(now.size))
	if seats.size() < LEAST:
		return
	var who := _company(seats.size())
	var ways := cafe.ways.of(s, cafe.world.base.pieces[seats[0].seat], s.layout)
	var docks := ways.filter(func(w: Dictionary) -> bool: return w.has("dock") and w.kind != "foot" and cafe.guests._berth_free(w.dock))
	docks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.kind in ["pier", "deck"]) > int(b.kind in ["pier", "deck"]))
	var boat := {}
	if not docks.is_empty():
		var way: Dictionary = docks[0]
		boat = {"id": cafe.serial(), "way": way, "phase": "in", "plan": CafeGuests._row(way.sea, way.dock), "party": [], "big": true}
		cafe.boats[boat.id] = boat
	elif ways.is_empty():
		return
	now.stage = "on"
	now.by = {}
	now["host"] = 0
	run = {"step": "in", "since": Clock.now, "ate": 0, "treats": 0, "menu": rec.menu.duplicate(true)}
	for i in who.size():
		var v := cafe.guests._new_visit(now.place, who[i], seats[i])
		v["party"] = now.kind
		v["hat"] = i
		v.seat_no = i
		if i == 0:
			now.host = v.id
		if not boat.is_empty():
			v.way = boat.way
			v.boat = boat.id
			boat.party.append(v.id)
			cafe.guests._go(v, "aboard", boat.plan)
		else:
			v.way = ways[i % ways.size()]
			v["late"] = i * 1.6
			cafe.guests._go(v, "afoot", NeighbourPose.still(v.way.land, NeighbourPose.WAIT, 0, Vector3.FORWARD))
	if not boat.is_empty():
		cafe._boat.rpc(boat.id, boat)
	_tell()
	_news(now.place, CafeTales.BEGINS % [now.title, _dishes(now)], NEAR)


## E on somebody at the table: whatever they were just talking about.
func hello(v: Dictionary) -> bool:
	if not v.has("party") or not v.phase in ["party", "waiting", "eating", "seating"]:
		return false
	v.hello = true
	_say(v, CafeTales.TALK[(int(v.id) + int(Clock.now / 5.0)) % CafeTales.TALK.size()][0])
	return true


func _all_guests() -> Array:
	return cafe.visits.values().filter(func(v: Dictionary) -> bool: return v.has("party"))


## In their chairs, with or without a plate.
func _sat() -> Array:
	return _all_guests().filter(func(v: Dictionary) -> bool: return v.phase in ["party", "waiting", "eating"])


func _guest(v: Dictionary, s: CafeSite, done: bool, at: Vector3, delta: float) -> bool:
	match String(v.phase):
		"afoot":
			if v.t > float(v.late) and not cafe.guests._walk_in(v, s, v.way.land):
				cafe.guests._leave(v, at)
			return true
		"seating":
			if done and v.t > 0.8:
				if cafe.guests._player_on(s.place(v.key), s):
					v.key = ""
				if not s.place(v.key).is_empty():
					cafe.guests._go(v, "party")
					if int(v.hat) % 3 == 1:
						_say(v, CafeTales.ARRIVE[int(v.hat) / 3 % CafeTales.ARRIVE.size()], 0.4)
				elif not cafe.guests._to_seat(v, s, at):
					cafe.guests._leave(v, at)
			return true
		"party":
			cafe.guests._still_there(v, s, at)
			return true
		"waiting":
			if cafe.guests._still_there(v, s, at):
				v.wait = float(v.wait) + delta      # the belt and the helpers go by it, nobody yawns
			return true
		"eating":
			if v.t > CafeGuests.EAT:
				_finished(v, s)
			return true
	return false


## An empty plate. It counts and pays like any other guest's, they just don't get up.
func _finished(v: Dictionary, s: CafeSite) -> void:
	var rec: Dictionary = cafe.places[v.place]
	v.hearts = cafe.guests._hearts(v, s)
	var bill: Dictionary = v.get("bill", {})
	v.erase("bill")
	if not bill.is_empty():
		var tip := roundi(int(bill.pay) * float(CafeData.TIPS[int(v.hearts)]))
		if String(v.server).begins_with("staff"):
			tip = ceili(tip * CafeBelt.tip_share(v.server))
			bill.server = ""
		bill.tip = tip
		for key: String in [bill.by, bill.server]:
			if not key.is_empty():
				now.by[key] = int(now.by.get(key, 0)) + 1
		cafe._settle_into(rec, bill)
	rec.hearts = float(rec.hearts) + int(v.hearts)
	rec.served = int(rec.served) + 1
	rec.today.guests = int(rec.today.guests) + 1
	rec.today.hearts = int(rec.today.hearts) + int(v.hearts)
	cafe.tell(v.place)
	run["treats" if v.get("treat", false) else "ate"] = int(run.get("treats" if v.get("treat", false) else "ate", 0)) + 1
	v["fed"] = true
	v.dish = ""
	v.plate = ""
	v.erase("fresh")
	cafe.guests._go(v, "party")


func _step(name_: String) -> void:
	run.step = name_
	run.since = Clock.now
	run.erase("did")
	_tell()


func _did(what: String) -> bool:
	var did: Dictionary = run.get_or_add("did", {})
	if did.has(what):
		return true
	did[what] = true
	return false


## The evening, one thing after the other. Every part of it goes on by itself after a while.
func _evening() -> void:
	var s := cafe.site(now.place)
	var all := _all_guests()
	if s == null or not cafe.places.has(now.place) or all.is_empty():
		_break_off()
		return
	var t := Clock.now - float(run.since)
	if t < -1.0:
		run.since = Clock.now               # the clock was put back
	var sat := _sat()
	var host: Dictionary = cafe.visits.get(int(now.host), sat[0] if not sat.is_empty() else all[0])
	if (Clock.part() > HOME or Clock.day() > int(now.day)) and not run.step in ["photo", "bye"]:
		_step("photo")
		return
	match String(run.step):
		"in":
			if sat.size() == all.size() or t > 60.0 and not sat.is_empty():
				_order_mains(sat)
				_step("mains")
		"mains":
			_chatter(sat)
			for v: Dictionary in sat:
				if v.phase == "waiting" and t > MAINS:
					# Bread will do.
					if not _did("bread%d" % (int(v.hat) % 2)):
						_say(v, CafeTales.BREAD[int(v.hat) % 2])
					v["fed"] = true
					v.dish = ""
					cafe.guests._go(v, "party")
				elif v.phase == "party" and not v.get("fed", false):
					_order_mains([v])           # somebody who sat down late
			if sat.all(func(v: Dictionary) -> bool: return v.get("fed", false) and v.phase == "party"):
				_plan_mishap(sat)
				_step("toast")
		"toast":
			var wait := 0.0
			if run.get("mishap", "") == "paper":
				wait = 8.4
				if not _did("paper"):
					_say(host, CafeTales.PAPER[0], 0.6)
					_say(_other(sat, host), CafeTales.PAPER[1], 4.4)
			if t > wait and not _did("toast"):
				var lines: Array = CafeTales.PARTIES[now.tale].toast
				_say(host, lines[0], 0.6)
				_say(host, lines[1], 4.4)
			if t > wait + 7.0 and not _did("cups"):
				_cups.rpc(now.place)
			if t > wait + 10.5:
				_step("treat")
		"treat":
			_treat(s, sat, host, t)
		"song":
			if cafe.show.party_song(now.place, host, t):       # somebody plays for them on the stage
				run["live"] = true
				return
			if run.get("live", false) and cafe.show.played_for():
				_step("photo")
				return
			if not _did("song"):
				run.since = Clock.now
				t = 0.0
				var player := _player(s)
				run["hum"] = player == null
				_say(host, CafeTales.HUM if player == null else (CafeTales.RECORD if player.kind == CosyCorner.RECORDS else CafeTales.BOX))
				_put_on(player)
				_tell()
			if t > 15.5:
				_step("photo")
		"photo":
			if not _did("photo"):
				_say(host, CafeTales.PHOTO[held % CafeTales.PHOTO.size()])
			if t > 4.2 and not _did("click"):
				_picture(s)
			if t > 7.0:
				_step("bye")
				_over(s, all)
		"bye":
			var left := all.filter(func(v: Dictionary) -> bool: return v.phase in ["party", "waiting", "eating"])
			var gone := all.size() - left.size()
			if not left.is_empty() and t > 1.0 + gone * 0.9:
				var v: Dictionary = left[-1]
				cafe.guests._leave(v, NeighbourPose.read(v.plan).at)
			elif left.is_empty() or t > 25.0:
				_end()


func _order_mains(list: Array) -> void:
	var rec: Dictionary = cafe.places[now.place]
	for v: Dictionary in list:
		v.dish = now.mains[int(v.hat) % now.mains.size()]
		v.wait = 0.0
		v.asked = Clock.now
		cafe.guests._go(v, "waiting")
		if int(v.hat) < 2:
			_say(v, CafeWords.order(Cafe.dish_name(rec, v.dish), v.id), 0.3 + int(v.hat) * 2.6)


## They talk to each other, a line and an answer at a time.
func _chatter(sat: Array) -> void:
	if Clock.now < float(run.get("talk", 0.0)) or sat.size() < 2:
		return
	run["talk"] = Clock.now + randf_range(8.0, 12.0)
	var n := int(run.get("said", held))
	run["said"] = n + 1
	var a: Dictionary = sat[randi() % sat.size()]
	var b := _other(sat, a)
	_say(a, CafeTales.TALK[n % CafeTales.TALK.size()][0])
	_say(b, CafeTales.TALK[n % CafeTales.TALK.size()][1], 3.2)


## Whoever sits closest.
func _other(sat: Array, v: Dictionary) -> Dictionary:
	var best := {}
	for one: Dictionary in sat:
		if one.id != v.id and one.plan.has("rest") and v.plan.has("rest") and (best.is_empty() or (one.plan.rest as Vector3).distance_squared_to(v.plan.rest) < (best.plan.rest as Vector3).distance_squared_to(v.plan.rest)):
			best = one
	return best if not best.is_empty() else v


## One thing goes wrong each time, by itself, and it's fine. Which one goes round.
func _plan_mishap(sat: Array) -> void:
	run["mishap"] = ["drop", "string", "paper"][held % 3]
	var guests := sat.filter(func(v: Dictionary) -> bool: return v.id != now.host)
	var a: Dictionary = guests[held % guests.size()] if not guests.is_empty() else sat[0]
	run["a"] = a.id
	run["b"] = _other(sat, a).id


func _mishap() -> void:
	if run.get("mishap", "") == "paper" or _did("mishap"):
		return
	var lines: Array = CafeTales.DROPPED if run.mishap == "drop" else CafeTales.STRING
	run["slip"] = Clock.now
	_tell()
	_say(cafe.visits.get(run.a, {}), lines[0], 1.3)
	_say(cafe.visits.get(run.b, {}), lines[1], 4.9)


## The cake, or whatever was made for it: they take it from the pass themselves.
func _treat(s: CafeSite, sat: Array, host: Dictionary, t: float) -> void:
	if not run.has("served"):
		if t < 0.5:
			return                              # nothing is taken off the pass before it's used
		var found := _treats_on(s)
		if not found.is_empty():
			run["served"] = Clock.now
			for v: Dictionary in sat:
				if found.is_empty():
					break
				var row: Dictionary = found.pop_front()
				v.dish = CafeMenu.key_of(row.item)
				v["treat"] = true
				cafe.guests.serve(v, row.item, row.by, "", row.trim)
			_tell()
			_say(sat[1 % sat.size()], CafeTales.TREAT[held % CafeTales.TREAT.size()], 1.2)
		elif t > 1.0 and not _did("ask"):
			_news(now.place, CafeTales.TREAT_NOW if not OwnDish.pages.size() > 0 else CafeTales.DISH_NOW)
		elif t > TREAT:
			_say(host, CafeTales.NO_TREAT)
			run["served"] = Clock.now - CafeGuests.EAT
		return
	var since := Clock.now - float(run.served)
	if since > 5.0:
		_mishap()
	if since > CafeGuests.EAT + 1.5 and (run.get("mishap", "") == "paper" or Clock.now - float(run.get("slip", Clock.now)) > 9.0) and sat.all(func(v: Dictionary) -> bool: return v.phase == "party"):
		_step("song")


## Treats that wait on the pass, one row for each plate, taken off it.
func _treats_on(s: CafeSite) -> Array:
	var out: Array = []
	if s.counter == null:
		return out
	var list := CafePass.hot(s.counter)
	var dishes: Array = list.map(func(row: Dictionary) -> String: return CafeMenu.key_of(row.get("item", "")) if int(row.get("n", 0)) > 0 else "")
	var most := _sat().size()
	for round_ in 2:
		# What nobody ordered for dinner first. If a main is all there is, that's a treat too.
		for i in list.size():
			if not dishes[i].is_empty() and is_treat(dishes[i]) and (dishes[i] in now.mains) == (round_ == 1):
				while out.size() < most:
					var row := CafePass.take(s.counter, list[i].get("item", ""), i)
					if row.is_empty():
						break
					out.append(row)
	if not out.is_empty():
		cafe.world.base._tell(s.counter)
	return out


## A record player in the place, or else a music box that has sparks.
func _player(s: CafeSite) -> Base.Piece:
	var box: Base.Piece = null
	for p: Base.Piece in cafe.world.base.pieces.values():
		if p.kind == CosyCorner.RECORDS and cafe.place_of(p) == s.sign_piece.id:
			return p
		if p.kind == MUSIC_BOX and box == null and cafe.place_of(p) == s.sign_piece.id and cafe.world.base.power.stock(p.id).x > 2.0:
			box = p
	return box


## If it's quiet, somebody puts it on, and off again when they leave.
func _put_on(p: Base.Piece) -> void:
	if p == null or p.data.get("power_on", false) or CosyCorner.playing(p.data) > 0:
		return
	if p.kind == MUSIC_BOX:
		p.data["power_on"] = true
	else:
		p.data["tune"] = 2
		p.data["since"] = Clock.now + 2.0
	cafe.world.base._tell(p)
	_tuned = p.id


# ------------------------------------------------------------------ the host: how it ends

## What they leave on top goes to everybody who cooked, served or was there.
func _over(s: CafeSite, all: Array) -> void:
	var rec: Dictionary = cafe.places[now.place]
	var asked := 0.0
	for i in int(now.size):
		asked += CafeMenu.price(now.mains[i % now.mains.size()], 1)
	asked += int(now.size) * 34.0
	var part := clampf((int(run.get("ate", 0)) + int(run.get("treats", 0))) / float(all.size() * 2), 0.0, 1.0)
	var purse := roundi(asked * EXTRA * (0.35 + 0.65 * part) * all.size() / float(now.size) * cafe.show.party_over())
	var shares: Dictionary = now.by.duplicate()
	for peer: int in _near_players(s):
		var key := Cafe.key_of(peer)
		if not key.is_empty():
			shares[key] = int(shares.get(key, 0)) + 2
	if shares.is_empty():
		shares[rec.owner] = 1
	var sum := 0
	for key: String in shares:
		sum += int(shares[key])
	var left := purse
	for key: String in shares:
		var some := mini(left, ceili(purse * int(shares[key]) / float(sum)))
		rec.share[key] = int(rec.share.get(key, 0)) + some
		left -= some
	rec.today.tips = int(rec.today.tips) + purse
	cafe.tell(now.place)
	for peer: int in cafe.world.players:
		if peer in _near_players(s):
			cafe._tell_all.rpc_id(peer, CafeTales.OVER % purse)
		elif shares.has(Cafe.key_of(peer)):
			cafe._tell_all.rpc_id(peer, CafeTales.OVER_FAR % purse)
	var bye: Array = CafeTales.BYE if part > 0.6 else CafeTales.BYE_LESS
	for i in mini(2, all.size()):
		_say(all[(i * 3 + held) % all.size()], bye[(held + i) % bye.size()], 0.4 + i * 3.0)
	_lift_needle()


func _end() -> void:
	held += 1
	good = FIRST
	rest = Clock.day() + REST
	now = {}
	run = {}
	_tell()


func _lift_needle() -> void:
	var p: Base.Piece = cafe.world.base.pieces.get(_tuned)
	if p != null and p.kind in [CosyCorner.RECORDS, MUSIC_BOX]:
		if p.kind == MUSIC_BOX:
			p.data["power_on"] = false
		else:
			p.data["tune"] = 0
		cafe.world.base._tell(p)
	_tuned = 0


## The sign went, or the chairs did. They come back tomorrow, with the same wishes.
func _break_off() -> void:
	var news: String = CafeTales.BROKEN_OFF % now.title
	for v: Dictionary in _all_guests():
		cafe.guests._leave(v, NeighbourPose.read(v.plan).at)
	_lift_needle()
	now.stage = "booked"
	now.day = Clock.day() + 1
	now.moved = true
	run = {}
	_tell()
	for peer: int in cafe.world.players:
		cafe._tell_all.rpc_id(peer, news)


func _near_players(s: CafeSite) -> Array:
	var at := CafeBelt.out(s, s.sign_piece.pos)
	return cafe.world.players.keys().filter(func(peer: int) -> bool:
		var p: Player = cafe.world.players[peer]
		return not p.frozen and not p.asleep and cafe.world.isles.player_pos(p).distance_to(at) < 22.0)


## A picture with everybody in it: two rows, whoever keeps the place in the middle in front.
func _picture(s: CafeSite) -> void:
	var peers := _near_players(s)
	var front: Array = []
	var back: Array = []
	for peer: int in peers.slice(0, 5):
		var p: Player = cafe.world.players[peer]
		var look: Dictionary = Save.look_of_me if p.local else Net.character_of(Net.roster.get(p.id, {}))
		front.append({"name": Net.name_of(peer), "look": look, "act": Gestures.CHEER if front.is_empty() else 0})
	var guests := _all_guests()
	guests.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.hat) < int(b.hat))
	for v: Dictionary in guests:
		var card := {"name": CafePeople.name_of(v.who), "look": look_of(v), "small": true}
		if int(v.hat) < 3 and front.size() < 5:
			front.append(card)
		else:
			back.append(card)
	var who: Array = []
	for row: Array in [[front, 3.3, 0.92, 0.0], [back, 4.40, 0.92, PhotoBooth.BENCH]]:
		var list: Array = row[0]
		# Whoever is behind looks out between two in front.
		var shift := 0.5 if row[0] == back and back.size() % 2 == front.size() % 2 else 0.0
		for i in list.size():
			var side := (i - (list.size() - 1) * 0.5) + shift
			# The first of a row stands in its middle, the next ones to the left and right.
			var card: Dictionary = list[_from_middle(i, list.size())]
			card.merge({"x": -side * float(row[2]), "y": row[3], "z": float(row[1]) + 0.10 * absf(side), "turn": -0.10 * side, "nod": 0.04}, true)
			who.append(card)
	var inside := cafe.world.base.wind_room(s.sign_piece.pos + Vector3.UP) or s.under
	for p: Base.Piece in s.tables:
		inside = inside or cafe.world.base.wind_room(p.pos + Vector3.UP)
	var photo := PictureBox.pack({"who": who, "for": now.title, "day": Clock.day(), "part": Clock.part(), "season": Seasons.of(Clock.day()), "back": PhotoBooth.INSIDE if inside else PhotoBooth.DECK})
	run["photo"] = photo
	_photo.rpc(photo, peers, now.place)


## Which of a row stands at place i, when number 0 belongs in the middle.
static func _from_middle(i: int, n: int) -> int:
	var order := range(n)
	order.sort_custom(func(a: int, b: int) -> bool:
		var from_a := absf(a - (n - 1) * 0.5)
		var from_b := absf(b - (n - 1) * 0.5)
		return from_a < from_b if from_a != from_b else a < b)
	return order.find(i)


# ------------------------------------------------------------------ remembering

func public() -> Dictionary:
	if now.is_empty():
		return {}
	var out := {}
	for key: String in ["who", "tale", "kind", "title", "place", "size", "mains", "day", "stage", "visit", "host"]:
		if now.has(key):
			out[key] = now[key]
	for key: String in ["step", "since", "mishap", "a", "b", "slip", "served", "hum"]:
		if run.has(key):
			out[key] = run[key]
	return out


func save_state() -> Dictionary:
	var kept := {}
	if now.get("stage", "") in ["booked", "on"]:
		kept = now.duplicate(true)
		kept.stage = "booked"               # in the middle of it: they come again
		for key: String in ["visit", "host", "by"]:
			kept.erase(key)
	return {"good": good, "rest": rest, "held": held, "asked": asked_for.slice(-12), "now": kept}


func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	good = int(data.get("good", 0))
	rest = int(data.get("rest", 0))
	held = int(data.get("held", 0))
	asked_for = data.get("asked", [])
	var kept: Dictionary = data.get("now", {})
	if CafeTales.PARTIES.has(kept.get("tale", "")) and kept.get("mains", []) is Array and CafePeople.known(kept.get("who", "")):
		kept.mains = kept.mains.filter(func(dish: Variant) -> bool: return dish is String and CafeMenu.exists(dish))
		if not kept.mains.is_empty():
			now = kept
			now["by"] = {}
			now["moved"] = kept.get("moved", false)
	shown = public()


func send_to(peer: int) -> void:
	_all.rpc_id(peer, public())


@rpc("authority", "reliable", "call_local")
func _all(row: Dictionary) -> void:
	shown = row
	_look = 0.0
	if row.get("step", "") == "song" and row.get("hum", false) and not _humming and not Net.dedicated:
		var s := cafe.site(row.place)
		if s != null and not s.tables.is_empty():
			_humming = true
			_hum(CafeBelt.out(s, s.tables[0].pos) + Vector3.UP * 1.1)
	elif row.get("step", "") != "song":
		_humming = false
	for v: Dictionary in cafe.visits.values():
		if v.has("party"):
			dress(v)


# ------------------------------------------------------------------ paws and prompts

func _asking(id: int) -> bool:
	return shown.get("stage", "") == "asking" and int(shown.place) == id and cafe.visits.get(int(shown.get("visit", 0)), {}).get("phase", "") == "asking"


func _question(h: Hands) -> void:
	h.prompt = CafeTales.ASKS % [CafePeople.name_of(shown.who), CafeTales.inside(shown.title), CafeTales.days(int(shown.day) - Clock.day()), shown.size, _dishes(shown)]
	h.keys = CafeTales.ASKS_KEYS
	if Controls.tapped("interact"):
		_answer.rpc_id(1, true)
	elif Controls.tapped("take_down"):
		_answer.rpc_id(1, false)


func asked_at(h: Hands, id: int) -> bool:
	if not _asking(id):
		return false
	_question(h)
	return true


## At the sign: somebody stands there with a question. True when that's all it says now.
func sign_hands(h: Hands, p: Base.Piece) -> bool:
	if asked_at(h, p.id):
		return true
	if shown.get("stage", "") == "on" and int(shown.place) == p.id:
		h.prompt = shown.title
		return true
	return false


## Or at the one who asks.
func guest_hands(h: Hands, v: Dictionary) -> bool:
	if not _asking(v.place) or int(shown.visit) != int(v.id):
		return false
	_question(h)
	return true


## On the sign: what's still missing for it. Whose party it is and when stands on the card that hangs there.
func sign_words(id: int) -> String:
	if shown.get("stage", "") != "booked" or int(shown.place) != id:
		return ""
	if Time.get_ticks_msec() > _words_at:       # chests are only looked through now and then
		_words_at = Time.get_ticks_msec() + 500
		_words = _lacking(id, true, 2)[0]           # one line
	var day := CafeTales.days(int(shown.day) - Clock.day())
	return CafeTales.SIGN_READY % day if _words.is_empty() else CafeTales.SIGN % [day, _words]


## The card under the sign, for whoever walks past.
func sign_state(id: int) -> String:
	if not shown.get("stage", "") in ["booked", "on"] or int(shown.place) != id:
		return ""
	return "%s\n%s" % [shown.title, CafeTales.days(int(shown.day) - Clock.day())]


func dress_sign(id: int, root: Node3D) -> void:
	var words := sign_state(id)
	if words.is_empty():
		return
	var card := Node3D.new()
	card.position = Vector3(CafeLooks.PADDLE.x, 0.445 if CafeDays.title(Cafe.shells(cafe.places.get(id, {}))).is_empty() else 0.30, CafeLooks.PADDLE.z)
	root.add_child(card)
	_put(card, PartyLooks.note())
	var size := CafeView._fit(words, 0.64, 0.30, 0.0019, 56, 26, 3)
	for s: float in [1.0, -1.0]:
		var l := cafe.view._label(card, words, size, 0.0019, CafeView.INK)
		l.width = 0.65 / 0.0019
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.line_spacing = -6.0
		l.position = Vector3(0, 0.020, 0.0095 * s)
		l.rotation.y = 0.0 if s > 0.0 else PI


# ------------------------------------------------------------------ how they look

## Party hats at a birthday, a bow tie at a wedding. The crew comes as it is.
func look_of(v: Dictionary) -> Dictionary:
	var look := CafePeople.look(v.who)
	if not v.has("party"):
		return look
	look = look.duplicate(true)
	var n := int(v.get("hat", 0))
	match String(v.party):
		"birthday":
			if v.who == "minnow":
				look.wear["hat"] = ["crown", 10]
			elif v.who != "ottilie":
				look.wear["hat"] = ["party_hat", [10, 1, 14, 4, 37, 17, 9][n % 7]]
		"wedding":
			if not FOLK.has(v.who) and not look.wear.has("neck"):
				look.wear["neck"] = ["bow_tie", [17, 1, 14, 9][n % 4]]
	return look


func boat_mesh(row: Dictionary) -> ArrayMesh:
	return PartyLooks.boat() if row.get("big", false) else CafeLooks.party_boat()


func boat_seat(row: Dictionary, n: int) -> Vector3:
	var seats := PartyLooks.SEATS if row.get("big", false) else CafeLooks.BOAT_SEATS
	return seats[n % seats.size()]


func _put(on: Node3D, mesh: Mesh) -> MeshInstance3D:
	return cafe.view._drawn(on, mesh)


## A cup for everybody at the table, a paper for whoever has something to read or to ask.
func dress(v: Dictionary) -> void:
	if Net.dedicated or not v.has("party") and not v.has("asks"):
		return
	var actor := cafe.view._body(v)
	if actor == null or actor.critter == null:
		return
	var sat: bool = v.has("party") and v.phase in ["party", "waiting", "eating"]
	var reads: bool = v.has("asks") and v.phase == "asking" or sat and int(v.id) == int(shown.get("host", 0)) and shown.get("step", "") == "toast"
	var candle: bool = sat and v.phase == "eating" and v.get("treat", false) and v.get("party", "") == "birthday" and (v.who == "ottilie" or int(v.get("hat", 0)) == 0 and shown.get("tale", "") != "gus")
	var state := "%s %s %s %s" % [sat, reads, candle, v.key]
	var had: Dictionary = _props.get(v.id, {})
	if had.get("state", "") == state:
		return
	forget(v.id)
	if not sat and not reads:
		return
	var row := {"state": state}
	_props[v.id] = row
	if sat:
		var s := cafe.site(v.place)
		var spot := s.place(v.key) if s != null else {}
		if not spot.is_empty():
			var table := Node3D.new()
			add_child(table)
			table.global_position = CafeBelt.out(s, spot.plate) - Vector3.UP * 0.018
			table.rotation.y = atan2(spot.face.x, spot.face.z)
			row["table"] = table
			var cup := _put(table, PartyLooks.cup(int(v.get("hat", 0))))
			cup.position = Vector3(-0.225, 0, 0.120)
			cup.rotation.y = 0.8
			row["cup"] = cup
			if candle:
				_put(table, PartyLooks.made("candle", PartyLooks.candle)).position = Vector3(0.03, 0.095, 0.02)
			var held := Node3D.new()
			actor.critter.hand.add_child(held)
			var mug := _put(held, PartyLooks.cup(int(v.get("hat", 0))))
			mug.position = Vector3(0.05, 0.035, -0.10)     # on the paw, and clear of their cheek
			mug.scale = Vector3.ONE * 1.35
			held.hide()
			row["held"] = held
	if reads:
		var paper := Node3D.new()
		actor.critter.hand.add_child(paper)
		_put(paper, PartyLooks.made("paper", PartyLooks.paper))
		row["paper"] = paper


func forget(id: int) -> void:
	var row: Dictionary = _props.get(id, {})
	for part: String in ["table", "held", "paper"]:
		if is_instance_valid(row.get(part)):
			row[part].queue_free()
	_props.erase(id)


## Every frame, after the usual poses.
func perform(actor: NeighbourActor, v: Dictionary) -> void:
	var c := actor.critter
	var t := Clock.now + float(int(v.id) % 17) * 1.31
	if v.has("asks"):
		if v.phase == "asking":
			CafeRegulars._paws(c, 1.20, 1.50 + 0.05 * sin(t * 2.1), 0.35)
			c.head.rotation.x = -0.10 * float(fposmod(t, 5.0) < 2.0)
			_upright(_props.get(v.id, {}), c)
		return
	if not v.has("party"):
		return
	var row: Dictionary = _props.get(v.id, {})
	var since := Clock.now - float(shown.get("since", 0.0))
	var host: bool = int(v.id) == int(shown.get("host", 0))
	var up := 0.0
	c.rotation.z = 0.0
	if v.phase == "party":
		match String(shown.get("step", "")):
			"toast":
				var from := (8.4 if shown.get("mishap", "") == "paper" else 0.0) + 4.6
				up = smoothstep(from, from + 0.5, since) * (1.0 - smoothstep(from + 4.6, from + 5.3, since))
				if host:
					# Up on the chair, so everybody can see.
					var high := smoothstep(0.0, 0.5, since) * (1.0 - smoothstep(from + 5.0, from + 5.6, since))
					c.sitting = high < 0.5
					c.position.y += 0.375 * high + 0.10 * sin(PI * clampf(since / 0.5, 0.0, 1.0))
					if up < 0.5:
						CafeRegulars._paws(c, 1.35, 1.60 + 0.05 * sin(t * 3.0), 0.35)
				else:
					_look_to(actor, int(shown.get("host", 0)), 0.9)
			"song":
				# Side to side, all together, with a clap on the first beat of each bar.
				var bar := Clock.now * TAU / (0.46 * 6.0)
				c.rotation.z = 0.10 * sin(bar)
				c.position.y += 0.02 * absf(sin(bar))
				c.talking = 0.35 * maxf(0.0, sin(Clock.now * 5.0 + int(v.id) * 2.0))
				var clap := absf(sin(bar))
				CafeRegulars._paws(c, 1.75, 1.75, -0.10 + 0.55 * clap)
				c.head.rotation.x = 0.06
			"photo":
				if since > 3.2 and since < 6.0:
					c.wave = Vector2(-1.55, 0.25 + 0.2 * sin(t * 9.0)) if int(v.id) % 2 else Vector2.ZERO
					c.head.rotation.x = 0.05
			"treat":
				if not v.get("treat", false):
					CafeRegulars._paws(c, 1.9, 1.9, 0.15)
	if row.has("held") and is_instance_valid(row.held):
		row.held.visible = up > 0.25
		if is_instance_valid(row.get("cup")):
			row.cup.visible = up <= 0.25
		if up > 0.0:
			# Up they go, and a small knock in the middle.
			c.working = -(0.25 + 0.50 * up + 0.07 * sin(Clock.now * 6.0) * up)
			c.head.rotation.x = 0.10 * up
	_upright(row, c)
	if row.has("paper") and is_instance_valid(row.paper):
		row.paper.visible = up <= 0.25
	_mishap_pose(actor, v)


## What's in the right paw stays upright, however far the arm is up.
func _upright(row: Dictionary, c: Critter) -> void:
	for part: String in ["held", "paper"]:
		if is_instance_valid(row.get(part)):
			row[part].rotation.x = c.working + (0.2 if part == "paper" else 0.0)


func _look_to(actor: NeighbourActor, other: int, share: float) -> void:
	var v: Dictionary = cafe.visits.get(other, {})
	var body := cafe.view._body(v) if not v.is_empty() else null
	if body == null or body == actor:
		return
	var to := body.position - actor.position
	var turn := wrapf(atan2(-to.x, -to.z) - actor.rotation.y, -PI, PI)
	actor.critter.head.rotation.y = lerpf(actor.critter.head.rotation.y, clampf(turn, -1.0, 1.0), share * 0.2)


func _mishap_pose(actor: NeighbourActor, v: Dictionary) -> void:
	if not shown.has("slip") or shown.get("step", "") != "treat":
		return
	var gone := Clock.now - float(shown.slip)
	var a := int(v.id) == int(shown.get("a", 0))
	var b := int(v.id) == int(shown.get("b", 0))
	if gone < 0.0 or gone > 9.0 or not a and not b:
		return
	var c := actor.critter
	if shown.mishap == "drop":
		if b and gone > 0.9:
			c.head.rotation.x = 0.16
			c.head.rotation.z = 0.10 * sin(gone * 2.2)
			if gone > 5.0:
				c.wave = Vector2(-1.65, -0.15)
		elif a and gone < 5.0:
			c.head.rotation.x = -0.35
	else:
		if a:
			c.head.rotation.y = 0.45 * sin(gone * 4.0)
			CafeRegulars._paws(c, 2.55 + 0.15 * sin(gone * 6.0), 2.55 - 0.15 * sin(gone * 6.0), 0.1)
		else:
			_look_to(actor, int(shown.a), 1.0)
			c.working = -0.75 - 0.1 * sin(gone * 5.0)


# ------------------------------------------------------------------ garlands, cake in the air, music

func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or cafe.world.me == null:
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_dress_room()
	_fly()


## The day it is, garlands hang over the biggest table: from wall to wall, or between two poles.
func _dress_room() -> void:
	var id := int(shown.get("place", 0))
	var today: bool = shown.get("stage", "") == "on" or shown.get("stage", "") == "booked" and int(shown.day) == Clock.day() and Clock.part() > CLEAR and Clock.part() < TOO_LATE
	var s := cafe.site(id) if today else null
	if s == null or s.tables.is_empty():
		_undress(true)
		return
	if not _room.is_empty() and int(_room.place) == id and int(_room.layout) == s.layout:
		return
	_undress()
	var root := Node3D.new()
	add_child(root)
	_room = {"place": id, "layout": s.layout, "root": root, "strings": []}
	var table: Base.Piece = s.tables[0]
	var most := -1
	for one: Base.Piece in s.tables:
		var n := s.places.filter(func(p: Dictionary) -> bool: return p.table == one.id).size()
		if n > most:
			most = n
			table = one
	# Over the middle of all the tables that stand together, with small flags round each.
	var middle := Vector3.ZERO
	var near := s.tables.filter(func(one: Base.Piece) -> bool: return one.pos.distance_to(table.pos) < 3.4 and absf(one.pos.y - table.pos.y) < 0.5)
	for one: Base.Piece in near:
		middle += one.pos / near.size()
		if CafeBelt.is_one(one) or one.kind in LivelyData.RAILS or Pieces.LIST[one.kind].has("seat"):
			continue
		var half := Base.size_of(one.kind, one.data) * 0.5
		var flags := _put(root, PartyLooks.skirt(Vector2(half.x, 0.0) if one.kind in NeighbourWalk.ROUND else Vector2(half.x, half.z)))
		flags.global_position = CafeBelt.out(s, Vector3(one.pos.x, Base.top_of(one) - 0.050, one.pos.z))
		flags.rotation.y = one.yaw
		_grow(flags)
	for pair: Array in _anchors(CafeBelt.out(s, middle), near, s):
		if pair.size() > 2:
			for foot: Vector3 in [pair[2], pair[3]]:
				var pole := _put(root, PartyLooks.pole((pair[0] as Vector3).y - foot.y))
				pole.global_position = foot
				_grow(pole)
		_string(root, pair[0], pair[1], 1.0)
	# A small one over the sign, so people out there see it too.
	var face := s.sign_piece
	var left_ := CafeBelt.out(s, face.pos + (CafeLooks.SIGN_FACE + Vector3(-0.60, 0.40, -0.02)).rotated(Vector3.UP, face.yaw))
	var right := CafeBelt.out(s, face.pos + (CafeLooks.SIGN_FACE + Vector3(0.60, 0.40, -0.02)).rotated(Vector3.UP, face.yaw))
	_string(root, left_, right, 0.62)
	Sfx.play_at("wrap", CafeBelt.out(s, table.pos) + Vector3.UP * 2.0, -10.0, 1.2, 18.0)


func _grow(n: Node3D) -> void:
	n.scale = Vector3(1, 0.02, 1)
	n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _string(root: Node3D, a: Vector3, b: Vector3, big: float) -> void:
	var to := b - a
	var long := to.length()
	if long < 0.5:
		return
	var m := _put(root, PartyLooks.garland(long, big))
	m.material_override = TokenLooks.skin()
	m.set_instance_shader_parameter("keep", Vector4(2, -100.0, _room.strings.size() * 0.31, 0.0))
	m.extra_cull_margin = 0.4
	m.global_position = a
	var x := to.normalized()
	var z := x.cross(Vector3.UP).normalized()
	m.global_basis = Basis(x, z.cross(x).normalized(), z)
	var full := m.transform
	m.transform = full.scaled_local(Vector3(0.02, 0.02, 1.0))
	m.create_tween().tween_property(m, "transform", full, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(_room.strings.size() * 0.25)
	_room.strings.append({"node": m, "full": full, "long": long})


## Where strings are tied: opposite walls over the table, up to three of them. [from, to], or with
## the feet of two poles behind it when there's nothing to tie them to.
func _anchors(at: Vector3, tables: Array, s: CafeSite) -> Array:
	var space := get_world_3d().direct_space_state
	var eye := at + Vector3.UP * 2.22
	var above := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.3, at + Vector3.UP * 2.6, World.SOLID))
	if not above.is_empty():
		eye.y = above.position.y - 0.16
	var hits: Array = []
	for i in 8:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0 + 0.22)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + dir * 8.5, World.SOLID))
		hits.append(hit.position + hit.normal * 0.045 if not hit.is_empty() and absf(hit.normal.y) < 0.4 and hit.position.distance_to(eye) > 0.7 else null)
	var out: Array = []
	for i in 4:
		if hits[i] != null and hits[i + 4] != null and (hits[i] as Vector3).distance_to(hits[i + 4]) < 14.0:
			out.append([hits[i], hits[i + 4]])
	if out.size() == 1:
		# Only one way across: two more from its ends, like a fan.
		for i in 8:
			if hits[i] != null and hits[(i + 3) % 8] != null and out.size() < 3 and (hits[i] as Vector3).distance_to(hits[(i + 3) % 8]) < 14.0:
				out.append([hits[i], hits[(i + 3) % 8]])
	if not out.is_empty():
		out.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_to(a[1]) < b[0].distance_to(b[1]))
		return out.slice(0, 3)
	for turn: float in [0.0, PI * 0.5, PI * 0.25, -PI * 0.25]:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, tables[0].yaw + turn)
		var reach := 0.0
		for one: Base.Piece in tables:
			var half := Base.size_of(one.kind, one.data) * 0.5
			var wide := absf(dir.dot(Vector3.RIGHT.rotated(Vector3.UP, one.yaw))) * half.x + absf(dir.dot(Vector3.BACK.rotated(Vector3.UP, one.yaw))) * half.z
			reach = maxf(reach, absf((CafeBelt.out(s, one.pos) - at).dot(dir)) + wide + 1.1)
		var feet: Array = []
		for side: float in [-1.0, 1.0]:
			var over := at + dir * reach * side + Vector3.UP * 1.2
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over - Vector3.UP * 2.4, World.SOLID))
			if not down.is_empty() and down.normal.y > 0.8 and absf(down.position.y - at.y) < 0.35 and space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, over, World.SOLID)).is_empty():
				feet.append(down.position)
		if feet.size() == 2:
			return [[feet[0] + Vector3.UP * 2.25, feet[1] + Vector3.UP * 2.25, feet[0], feet[1]]]
	return []


func _undress(softly := false) -> void:
	if _room.is_empty():
		return
	var root: Node3D = _room.root
	_room = {}
	if not is_instance_valid(root):
		return
	if not softly:
		root.queue_free()
		return
	for n: Node3D in root.get_children():
		n.create_tween().tween_property(n, "scale", n.scale * Vector3(1.0, 0.02, 1.0), 0.6).set_ease(Tween.EASE_IN)
	var away := root.create_tween()
	away.tween_interval(0.7)
	away.tween_callback(root.queue_free)


## The piece of cake that lands on somebody's hat, or the end of a string that comes down.
func _fly() -> void:
	var gone := Clock.now - float(shown.get("slip", -100.0))
	var live: bool = shown.has("slip") and shown.get("step", "") == "treat" and gone >= 0.0 and gone < 9.2
	if not live:
		if _room.has("bit"):
			if is_instance_valid(_room.bit):
				_room.bit.queue_free()
			_room.erase("bit")
			_room.erase("landed")
		return
	if _room.is_empty():
		return
	var va: Dictionary = cafe.visits.get(int(shown.get("a", 0)), {})
	var vb: Dictionary = cafe.visits.get(int(shown.get("b", 0)), {})
	var a := cafe.view._body(va) if not va.is_empty() else null
	var b := cafe.view._body(vb) if not vb.is_empty() else null
	if a == null or b == null or a.critter == null or b.critter == null:
		return
	if shown.mishap == "drop":
		if not _room.has("bit"):
			var bit := Node3D.new()
			_room.root.add_child(bit)
			var m := _put(bit, PartyLooks.piece(va.get("dish", "")))
			CafeView._fit_mesh(m, 0.26)
			m.position.y += 0.05
			m.rotation.z = 0.14
			_room["bit"] = bit
			Sfx.play_at("plop", a.critter.head.global_position, -8.0, 1.5, 16.0)
		var piece: Node3D = _room.bit
		if not is_instance_valid(piece):
			return
		var s := cafe.site(shown.place)
		var spot := s.place(va.get("key", "")) if s != null else {}
		var from := CafeBelt.out(s, spot.plate) + Vector3.UP * 0.05 if not spot.is_empty() else a.critter.head.global_position
		var top := _top_of(b.critter)
		if gone < 0.9:
			var k := gone / 0.9
			piece.global_position = from.lerp(top.origin, k) + Vector3.UP * 4.0 * 0.55 * k * (1.0 - k)
			piece.rotation = Vector3(k * TAU, k * 2.0, 0)
		else:
			if not _room.has("landed"):
				_room["landed"] = true
				Sfx.play_at("plop", top.origin, -5.0, 0.8, 18.0)
			var squash := 0.35 * exp(-(gone - 0.9) * 5.0) * cos((gone - 0.9) * 16.0)
			var out := smoothstep(8.3, 9.1, gone)
			piece.global_transform = top * Transform3D(Basis.from_scale(Vector3(1.0 + squash * 0.6, 1.0 - squash, 1.0 + squash * 0.6) * (1.0 - 0.98 * out)), Vector3.ZERO)
	else:
		if not _room.has("bit"):
			var bit := _put(_room.root, PartyLooks.tangle())
			bit.material_override = TokenLooks.skin()
			_room["bit"] = bit
			Sfx.play_at("snap", a.critter.head.global_position + Vector3.UP * 0.8, -12.0, 1.4, 16.0)
		var loop: MeshInstance3D = _room.bit
		if is_instance_valid(loop):
			var down := smoothstep(0.25, 0.8, gone) * (1.0 - smoothstep(8.2, 9.0, gone))
			var on := _top_of(a.critter)
			loop.global_transform = on * Transform3D(Basis.from_scale(Vector3.ONE * maxf(0.02, down)), Vector3(0, 0.9 * (1.0 - down) - 0.10 - _hat_of(a.critter), 0))
		if not _room.strings.is_empty() and is_instance_valid(_room.strings[0].node):
			# One end lets go and swings down by the wall, and somebody ties it up again later.
			var string: Dictionary = _room.strings[0]
			var fall := smoothstep(0.0, 0.55, gone) * (1.0 - smoothstep(8.2, 9.1, gone))
			var swing := 0.16 * exp(-gone * 0.8) * sin(gone * 5.0)
			var full: Transform3D = string.full
			string.node.transform = full * Transform3D(Basis(Vector3.BACK, -1.18 * fall + swing * fall), Vector3.ZERO)
			string.node.scale = Vector3.ONE * (1.0 - 0.38 * fall)


## The top of somebody's head or hat, in the world.
static func _hat_of(c: Critter) -> float:
	var hat: String = c.look.get("wear", {}).get("hat", [""])[0]
	return {"": 0.0, "party_hat": 0.355, "flower_crown": 0.05, "crown": 0.14}.get(hat, 0.14)


static func _top_of(c: Critter) -> Transform3D:
	var t := c.fig.on_head(0.0, 1.35, 0.0)
	return c.head.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, (t.origin + Vector3.UP * _hat_of(c)) * c.head.global_transform.basis.get_scale().y)


@rpc("authority", "reliable", "call_local")
func _cups(id: int) -> void:
	var s := cafe.site(id)
	if Net.dedicated or s == null or s.tables.is_empty():
		return
	for i in 4:
		var at := CafeBelt.out(s, s.places[i % s.places.size()].plate) + Vector3.UP * 0.6
		get_tree().create_timer(0.09 * i + 0.02, false).timeout.connect(func() -> void: Sfx.play_at("clink", at, -9.0, 1.0 + 0.11 * i, 20.0))


## The tune people hum, from the middle of the table, once round.
func _hum(at: Vector3) -> void:
	CafeTokens.sound("table_tune", at, -4.0, 1.0, 26.0)


# ------------------------------------------------------------------ the picture

@rpc("authority", "reliable", "call_local")
func _photo(photo: String, peers: Array, id: int) -> void:
	var me := cafe.world.me
	if Net.dedicated or me == null or PictureBox.unpack(photo).is_empty():
		return
	var s := cafe.site(id)
	if s != null and not s.tables.is_empty() and DisplayServer.get_name() != "headless":
		var at := CafeBelt.out(s, s.tables[0].pos) + Vector3.UP * 1.7
		Sfx.play_at("shutter", at, 0.0, 1.0, 26.0)
		if Settings.now.flashes:
			var light := OmniLight3D.new()
			light.light_color = Color("fff3d6")
			light.omni_range = 9.0
			light.light_energy = 4.0
			add_child(light)
			light.global_position = at
			var fade := light.create_tween()
			fade.tween_property(light, "light_energy", 0.0, 0.35)
			fade.tween_callback(light.queue_free)
	if not me.id in peers:
		return
	PictureBox.keep(photo)
	Save.tally_up("pictures")
	cafe.world.together.pictures._show_card(photo)
