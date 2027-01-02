class_name CafeHands
extends RefCounted
## A player's paws in a restaurant. Everything happens in the world with what you hold: a dish
## goes on the board, on the pass or in front of a guest, a cloth clears a table, a tray carries.

const GUEST_REACH := 4.6
const TIGHT := 0.945                # how straight you look at somebody
const STARS := "★"
const TRAY_MOST := 4                # with a clean plate out of a dishwasher
const ASKS := {"serve": "serve", "cook": "cook", "clear": "clear tables", "greet": "greet guests", "fish": "fish", Barista.JOB: "make coffee"}

var cafe: Cafe
var page := 0                       # of the guest book
var offer := 0                      # which recipe you know the chalk offers next
var tail := ""                      # added to what you see when you look at somebody who works here
var _short := ""                    # what an order still needs, looked up now and then
var _short_at := 0
var _left_key: Array = []           # what _left_n was counted for
var _left_n := 0


func reset() -> void:
	page = 0
	offer = 0


func _look(p: Player, at: Vector3, reach: float) -> float:
	var to := at - p.eye()
	if to.length_squared() > reach * reach or to.length_squared() < 0.01:
		return -1.0
	return (p.look_basis() * Vector3.FORWARD).dot(to.normalized())


func _exchange(id: int, action: String, lane: String, item: String, spot: int) -> void:
	var p := cafe.world.base.piece_of(id)
	if p != null:
		cafe.world.base.kitchen.exchange(p, action, lane, item, spot)


# ------------------------------------------------------------------ the tray

func tray_room() -> int:
	var here := _nearest(cafe.world.me.global_position) if cafe.world.me != null and not cafe.lively.pieces(LivelyData.WASHER).is_empty() else 0
	return tray_size(cafe.best_shells()) + int(here > 0 and cafe.lively.washer.spare(here) > 0)


static func tray_size(shells: int) -> int:
	return 3 if shells >= 2 else 2


## What stands on the tray, without what's no longer in the pack.
func on_tray() -> Array:
	if not Save.cafe_tray is Array:
		Save.cafe_tray = []
	var seen := {}
	var out: Array = []
	for item: Variant in Save.cafe_tray:
		if item is String and int(seen.get(item, 0)) < Save.count(item) and out.size() < TRAY_MOST:
			seen[item] = int(seen.get(item, 0)) + 1
			out.append(item)
	if out != Save.cafe_tray:
		Save.cafe_tray = out
	return out


## A plate the host let us have while the tray was in our paws.
func trayed(item: String) -> void:
	Save.cafe_tray = on_tray() + [item]
	_show_tray()


func _off_tray(item: String) -> void:
	var list := on_tray()
	list.erase(item)
	Save.cafe_tray = list
	_show_tray()


func _show_tray() -> void:
	cafe._tray.rpc(Save.cafe_tray)


## Why this shouldn't be eaten by a click that missed: somebody close by waits for it, or it's a dish
## and there are guests, or the sign of an open restaurant. "" when it's only ours.
func waits_for(p: Player, item: String) -> String:
	var dish := Cookbook.serving(item)
	var others := false
	for v: Dictionary in cafe.visits.values():
		if not v.phase in ["reading", "choosing", "waiting"] or cafe.guests.head_of(v).distance_to(p.eye()) > 7.0:
			continue
		if v.phase == "waiting" and v.dish == CafeMenu.key_of(item):
			return "%s is waiting for that" % CafePeople.name_of(v.who)
		others = true
	var scoop := cafe.world.scoop
	for v: Dictionary in scoop.swimmers.values() if ScoopData.treat(item) else []:
		if v.phase == "queue" and ScoopData.same(item, v.want) and scoop.head_of(v).distance_to(p.eye()) < 7.0:
			return "%s is waiting for that" % ScoopPeople.name_of(v.who)
	if dish and others:
		return "There are guests here to eat"
	for id: int in cafe.places if dish and cafe.guests.open_now() else {}:
		var s := cafe.site(id)
		if cafe.places[id].open and s != null and s.out(s.sign_piece.pos).distance_to(p.global_position) < 4.0:
			return "The restaurant is open"
	return ""


## The plate in our paws, or the one on our tray, that is this dish.
func _plate_for(p: Player, dish: String) -> String:
	if p.held_item == CafeData.TRAY:
		for item: String in on_tray():
			if CafeMenu.key_of(item) == dish:
				return item
		return ""
	return p.held_item if CafeMenu.key_of(p.held_item) == dish and not Baking.whole(p.held_item) else ""


# ------------------------------------------------------------------ people, tables and order cards

## On the Willow: the same, and the hand bell. The ship's own keys come after.
func aboard(h: Hands, ship: Ship) -> bool:
	if ship.cabin.sign_id == 0 and cafe.visits.is_empty():
		return false
	return people(h) or ring_held(h)


## True when what we look at used the keys.
func people(h: Hands) -> bool:
	tail = ""
	var p := h.player
	if cafe.world.scoop.hands.people(h):         # swimmers at the ice cream counter, and a cone for a neighbour
		return true
	if cafe.world.print_shop.hands.people(h):    # who came for a print
		return true
	if cafe.stock.hands.market(h):
		return true
	if p.swimming or cafe.places.is_empty():
		return false
	# A question at the sign is answered first, whoever else walks by in front of it.
	var sign_ := h.aimed_piece()
	if sign_ != null and sign_.kind == CafeData.SIGN and cafe.party.asked_at(h, sign_.id):
		return true
	if _hiring(h):
		return true
	var best := {}
	var most := TIGHT
	for v: Dictionary in cafe.visits.values():
		if v.phase in ["rowing", "aboard", "out", "homeward"]:
			continue
		var head := cafe.guests.head_of(v)
		# On their feet all of them counts, at the table only what's above it.
		var bit := head - Vector3.UP * 0.2 if v.phase in CafeRegulars.SAT else cafe.world.isles.nearest_bit(p, head - Vector3.UP * 0.95, NeighbourTalk.TALL)
		var d := _look(p, bit, GUEST_REACH)
		if d > most:
			most = d
			best = v
	# What needs doing comes before small talk. Looking down at a nutshell belt is for its plates.
	var belt := cafe.belt.under_look(h) or cafe.lively.train.under_look(h)
	if best.get("phase", "") == "waiting" and not belt:
		return _guest(h, best)
	for row: Dictionary in cafe.left.values():
		if _look(p, cafe.out(row.place, row.at) + Vector3.UP * 0.05, 3.3) > 0.955:
			return _table(h, row)
	if belt:
		return false
	if not best.is_empty():
		return _guest(h, best)
	var card := cafe.view.card_at(p)
	if card > 0 and cafe.visits.has(card):
		return _card(h, cafe.visits[card])
	return cafe.regulars.look(h)


func _guest(h: Hands, v: Dictionary) -> bool:
	var p := h.player
	var rec: Dictionary = cafe.places.get(v.place, {})
	var name_ := CafePeople.name_of(v.who)
	if cafe.party.guest_hands(h, v) or ElectricCafe.hands(cafe, h, v):
		return true
	if cafe.lively.popcorn.guest_hands(h, v):
		return true
	if v.phase == "waiting":
		var dish := Cafe.dish_name(rec, v.dish)
		var item := _plate_for(p, v.dish)
		if not item.is_empty():
			h.prompt = "LMB  Serve %s" % name_
			h.keys = _first_big(cafe.caught.said(v.dish))
			if Controls.tapped("reel"):
				_exchange(v.place, "serve", "guest", item, v.id)
				if p.held_item == CafeData.TRAY:
					_off_tray(item)
				p.swing()
			return true
		h.prompt = "%s would like %s\nE  Say hello" % [name_, dish.to_lower() + ElectricCafe.beside(v)]
	elif ElectricCafe.wants(v):
		h.prompt = "%s would like %s\nE  Say hello" % [name_, Drinks.one(v.drink)]
	else:
		h.prompt = "E  Say hello to %s" % name_
		if v.phase == "eating" and not String(v.get("fresh", "")).is_empty():
			h.prompt += "\n%s, %s" % [Cafe.dish_name(rec, v.dish), v.fresh]
	if Controls.tapped("interact"):
		cafe.ask(v.place, "hello", {"visit": v.id})
	# Nothing else while we look at a guest: a click shouldn't eat their dinner in front of them.
	return true


## One press takes all of it: the plate, the coins and whatever they left.
func _table(h: Hands, row: Dictionary) -> bool:
	var due := int(row.pay) + int(row.tip)
	var gift: String = row.gift
	var whole := h.player.held_item == CafeData.CLOTH or cafe.lively.washer.working(row.place) != null
	var s := cafe.site(row.place)
	var coins := (", $%d for the till" if s != null and s.counter != null else " and $%d") % due if due > 0 else ""
	h.prompt = "E  Clear the whole table" if whole else "E  Take the plate%s" % coins
	if not gift.is_empty():
		h.prompt += "\n" + CafeRegulars.left_words(row)
	if Controls.tapped("interact"):
		if not gift.is_empty() and not whole and Save.room_for({gift: 1}):
			_exchange(row.place, "take", "gift", gift, row.id)
		else:
			cafe.ask(row.place, "clear", {"left": row.id})
		h.player.swing()
	return true


## An order over the stove: what goes in, and E to cook it.
func _card(h: Hands, v: Dictionary) -> bool:
	h.prompt = CafeMenu.needs_text(v.dish)
	h.prompt = h.prompt[0].to_upper() + h.prompt.substr(1)
	if Time.get_ticks_msec() > _short_at:
		_short_at = Time.get_ticks_msec() + 600
		_short = CafeMenu.short_of(v.dish, stock(h.player))
	if not _short.is_empty():
		h.prompt = "You still need %s" % _short
	var cook: String = v.get("cook", "")
	if not cook.is_empty() and cook != Save.player_name.left(16):
		h.keys = "%s is cooking this" % cook
		return true
	h.keys = "E  Leave it" if not cook.is_empty() else "E  Cook this"
	if Controls.tapped("interact"):
		cafe.ask(v.place, "card", {"visit": v.id})
		if cook.is_empty() and (Cookbook.DISHES.has(v.dish) and Save.kitchen_learned.has(v.dish) or OwnDish.pages.has(v.dish) and CafeMenu.vessel(v.dish) in ["pan", "pot"]):
			var stove := cafe.view.card_stove(int(v.id))
			if stove != null:
				cafe.world.base.kitchen.work(stove, "card", "card", 0.0, v.dish)
				h.cooking._guide = stove.id
	return true


# ------------------------------------------------------------------ asking neighbours to work here

func _hiring(h: Hands) -> bool:
	var p := h.player
	var job: String = CafeStaff.JOBS.get(p.held_item, "")
	var n := cafe.world.neighbours
	for home: int in n.homes:
		var actor: NeighbourActor = n.actors.get(home)
		if actor == null or _look(p, actor.position + Vector3.UP * 0.75, GUEST_REACH) < 0.93:
			continue
		var who: String = n.homes[home].who
		var row := cafe.staff.row_of(home)
		var works := cafe.staff.place_of(home)
		if not row.is_empty():
			var now := cafe.stock.hands.about(home)
			tail = "\n" + (now if now else "%s here, %s, $%d a day" % [CafeWords.JOB_NAMES[row.job], CafeStaff.LEVEL_WORDS[CafeStaff.level(row)], CafeStaff.wage(row)] + cafe.stock.hands.bucket(home))
		if job.is_empty() or row.get("tool", "") == p.held_item:
			return false
		var id := works if works > 0 else _nearest(actor.position)
		if id == 0:
			var at_sea: bool = cafe.places.keys().any(func(place: int) -> bool: return place < 0)
			tail = "\n" + (CafeAfloat.SEASICK if at_sea else "%s could work here if you had a restaurant") % CafePeople.name_of(who)
			return false
		# E still talks, the click is the question.
		var hello := n.talk.hands(p)
		h.prompt = (tail.strip_edges() + "\n" if tail else "") + (hello if not hello.is_empty() else CafePeople.name_of(who))
		h.prompt += ("    " if tail else "\n") + "LMB  Ask %s to %s here" % [CafePeople.name_of(who), ASKS[job]]
		if Controls.tapped("reel"):
			_exchange(id, "serve", "hire", p.held_item, home)
		return true
	return false


func _nearest(at: Vector3) -> int:
	var best := CafeStaff.COMMUTE
	var id := 0
	for key: int in cafe.places:
		var s: Base.Piece = cafe.world.base.pieces.get(key)      # nobody walks to work on a ship
		if s != null and s.pos.distance_to(at) < best:
			best = s.pos.distance_to(at)
			id = key
	return id


# ------------------------------------------------------------------ the pieces

func piece(h: Hands, p: Base.Piece) -> bool:
	if p != null and p.kind == ScoopData.BAR:
		return cafe.world.scoop.hands.piece(h, p)
	if p != null and p.kind == PrintData.COUNTER:
		return cafe.world.print_shop.hands.piece(h, p)
	if p != null and p.kind == CafeShow.KIND:
		return cafe.show.look(h, p)
	if p != null and p.kind == ElectricData.BAR:
		return CoffeeBar.look(cafe, h, p)
	if p == null or not p.kind in CafeData.KINDS:
		return false
	# A hammer with nothing on it lets the thing say what it's for. X and the right button stay the hammer's.
	var bare := h.player.held == "hammer" and h.builder.kind.is_empty() and not Controls.tapped("interact")
	if bare and p.kind in [CafeData.BOARD, StockData.BOARD]:
		h.prompt = str(Pieces.LIST[p.kind].about)          # X takes a line off there, so only with the hammer away
		return false
	if h.player.building() and h.player.held == "hammer" and (not bare or p.kind == CafeData.SIGN) and not Controls.tapped("interact"):
		# Whoever just put up the sign still has the hammer in their paws.
		var s := cafe.site(p.id) if p.kind == CafeData.SIGN else null
		if s != null and cafe.places.has(p.id):
			h.prompt = s.step(cafe.places[p.id].menu)
		return false
	if h.player.held in ["brush", "bucket"]:
		return false
	match p.kind:
		CafeData.SIGN:
			_sign(h, p)
		CafeData.BOARD:
			_board(h, p)
		CafeData.PASS:
			_pass(h, p)
		CafeData.ICEBOX:
			_icebox(h, p)
		CafeBelt.KIND, CafeBelt.LONG:
			cafe.belt.hands(h, p)
		CafeData.TANK:
			h.prompt = "They work here. Nobody in it is on the menu"
		StockData.BOARD:
			cafe.stock.hands.board(h, p)
		CafeData.LANTERN:
			return false
		_:
			cafe.lively.hands(h, p)
	if bare:
		h.keys = "RMB  Pieces    X  Take away"
		return false
	return true


## The sign says one thing at a time: what to do next, or what you can do now.
func _sign(h: Hands, p: Base.Piece) -> void:
	var rec: Dictionary = cafe.places.get(p.id, {})
	var s := cafe.site(p.id)
	if rec.is_empty() or s == null:
		h.prompt = "Restaurant sign"
		return
	if cafe.party.sign_hands(h, p):
		return
	var menu: Array = rec.menu
	var need := s.step(menu)
	var held := CafeMenu.key_of(h.player.held_item)
	# Until there's a board, a dish held up here goes on the menu, and the first one opens the place.
	if s.board == null and not s.places.is_empty() and not held.is_empty() and not menu.any(func(line: Dictionary) -> bool: return line.dish == held):
		var full: bool = menu.size() >= int(CafeData.LINES[Cafe.shells(rec)])
		h.prompt = "LMB  %s %s" % ["Put on the menu:" if rec.open else "Open with", CafeMenu.title(held).to_lower()]
		if full:
			h.prompt += "\nIt takes the place of %s" % Cafe.dish_name(rec, menu[0].dish).to_lower()
		if Controls.tapped("reel"):
			cafe.ask(p.id, "start", {"dish": held})
		return
	if not need.is_empty():
		h.prompt = need
		if menu.is_empty() and s.tables.is_empty() and _any_out_there(p):
			_seats(h, p, s)
		return
	var words := _matters(p, rec, s)
	h.prompt = "%s%s\nE  %s" % ["Open" if rec.open else "Closed", ". " + words if words else "", "Close for today" if rec.open else "Open"]
	if int(rec.served) > 0:
		h.prompt += "    RMB  Give it a name"
		if Controls.tapped("pick_piece"):
			h.wants_panel.emit("cafe_name", p.id)
	_seats(h, p, s)
	if Controls.tapped("interact"):
		cafe.ask(p.id, "close" if rec.open else "open")


## Where guests may sit: the line on the floor (CafeLine), painted from above (CafePlan).
func _seats(h: Hands, p: Base.Piece, s: CafeSite) -> void:
	if p.id < 0:
		return                                     # a ship ends by itself
	var n := s.places.size()
	var more := _left_out(p, s)
	var rest := "    " if more == 0 else ". %d table%s nearby %s used yet\n" % [more, "" if more == 1 else "s", "isn't" if more == 1 else "aren't"]
	h.prompt += "\n%d seat%s for guests%sR  Expand it" % [n, "" if n == 1 else "s", rest]
	if Controls.tapped("turn"):
		h.wants_panel.emit(CafeGrow.KIND, p.id)


## Tables with a seat beside them that no restaurant counts, though this sign could. Counted again when something was built.
func _left_out(p: Base.Piece, s: CafeSite) -> int:
	var key := [p.id, s.layout, s.painted]
	if key != _left_key:
		_left_key = key.duplicate(true)
		_left_n = 0
		var all := cafe.world.base.pieces.values().filter(func(q: Base.Piece) -> bool:
			return CafeSite.paintable(CafeSite.square(q.pos), p.pos) and CafeSite.for_guests(q) and cafe.holder(q.pos) == 0)
		for q: Base.Piece in all:
			if CafeSite.is_table(q) and all.any(func(r: Base.Piece) -> bool: return Pieces.LIST[r.kind].has("seat") and absf(r.pos.y - q.pos.y) < 1.0 and r.pos.distance_to(q.pos) < 2.2):
				_left_n += 1
	return _left_n


## A table that's near the sign and still not part of it.
func _any_out_there(p: Base.Piece) -> bool:
	return cafe.world.base.pieces.values().any(func(q: Base.Piece) -> bool:
		return q.pos.distance_squared_to(p.pos) < CafeData.REACH ** 2 and CafeSite.is_table(q))


## The one thing that matters most at the sign: why nobody can come, a party, what the kitchen is
## short of, or what the next shell brings. "" for a new place.
func _matters(p: Base.Piece, rec: Dictionary, s: CafeSite) -> String:
	if not String(rec.shut).is_empty():
		return rec.shut
	if p.id < 0 and at_sea(p.id, rec):
		return at_sea(p.id, rec)
	if int(rec.served) <= 0:
		return ""
	if rec.open and not cafe.guests.open_now():
		return CafeGuests.ASLEEP
	for words: String in [cafe.party.sign_words(p.id), cafe.stock.hands.sign_line(p.id, rec, s)]:
		if words:
			return words
	return standing(rec)


## What a sign on the Willow says about where she lies, "" when there's nothing new.
func at_sea(id: int, rec: Dictionary) -> String:
	var where := cafe.afloat.region(id)
	if not rec.open:
		if where.is_empty() or cafe.afloat.been(rec, where) > 0:
			return ""
		return "Nobody %s has eaten here yet" % CafeSeafolk.place_words(where)
	if not rec.get("staff", {}).is_empty() and int(rec.today.guests) == 0:
		return "Your helpers get seasick. They stay ashore"
	return ""


## What's in the chests near a cook: those of the ship when we're on one.
func stock(p: Player) -> Dictionary:
	var ship := cafe.world.shipyard.aboard(p.id)
	if ship == null or ship.cabin == null:
		return cafe.world.base.stock_near(p.global_position)
	var out := {}
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind in Cabin.HOLDS:
			for item: String in room.data.get("items", {}):
				out[item] = int(out.get(item, 0)) + int(room.data.items[item])
	return out


## What the next shell brings, and whether it's close.
static func standing(rec: Dictionary) -> String:
	var n := Cafe.shells(rec)
	if n >= CafeData.SHELLS.size() - 1:
		return "Five shells. People row here from all over"
	var part := (float(rec.hearts) - float(CafeData.SHELLS[n])) / float(CafeData.SHELLS[n + 1] - CafeData.SHELLS[n])
	return "%s: %s" % ["The next shell is close" if part > 0.7 else "The next shell brings", CafeData.NEXT[n]]


func _board(h: Hands, p: Base.Piece) -> void:
	var id := cafe.place_of(p)
	var rec: Dictionary = cafe.places.get(id, {})
	if rec.is_empty():
		h.prompt = "Put it near your restaurant sign"
		return
	var menu: Array = rec.menu
	var room: int = CafeData.LINES[Cafe.shells(rec)]
	var at := CafeLooks.line_at(p, h._piece_hit.get("position", p.pos), room)
	var held := CafeMenu.key_of(h.player.held_item)
	var on := menu.any(func(line: Dictionary) -> bool: return line.dish == held)
	cafe.view.point_line(p.id, at)
	# A dish in the paws can only mean one thing.
	if not held.is_empty() and not on and menu.size() < room:
		h.prompt = "LMB  Put %s on the menu" % CafeMenu.title(held).to_lower()
		if Controls.tapped("reel"):
			cafe.ask(id, "chalk", {"dish": held, "at": at} if at < menu.size() else {"dish": held})
		return
	if at < menu.size():
		h.prompt = "E  Change the price    RMB  Name it"
		h.keys = "X  Wipe it off" if at == 0 else "R  Make it today's special    X  Wipe it off"
		var caught := cafe.caught.board_words(menu[at].dish).strip_edges()
		if caught:
			h.prompt = "%s\n%s    %s" % [caught, h.prompt, h.keys]
			h.keys = ""
		for key: Array in [["interact", "price"], ["turn", "special"], ["take_down", "wipe"]]:
			if Controls.tapped(key[0]) and (key[1] != "special" or at > 0):
				cafe.ask(id, key[1], {"at": at})
				return
		if Controls.tapped("pick_piece"):
			cafe.view.naming = at
			h.wants_panel.emit("cafe_dish", id)
		return
	var known := CafeMenu.all().filter(func(key: String) -> bool:
		return CafeMenu.known(key) and not menu.any(func(line: Dictionary) -> bool: return line.dish == key))
	if known.is_empty():
		h.prompt = "Hold up a dish to put it here"
		return
	# What they can cook at a stove comes before the campfire's recipes.
	var pick: String = known[posmod(offer, known.size())]
	h.prompt = "LMB  Write down %s" % CafeMenu.title(pick).to_lower()
	h.keys = "RMB  Another dish you know"
	if Controls.tapped("pick_piece"):
		offer += 1
	elif Controls.tapped("reel"):
		cafe.ask(id, "chalk", {"dish": pick})


func _pass(h: Hands, p: Base.Piece) -> void:
	var id := cafe.place_of(p)
	var rec: Dictionary = cafe.places.get(id, {})
	var player := h.player
	var hit: Vector3 = h._piece_hit.get("position", p.pos)
	match CafeLooks.part_at(p, hit):
		"till":
			_till(h, id, rec)
			return
		"bell":
			h.prompt = "E  Ring the bell"
			if not rec.is_empty() and Controls.tapped("interact"):
				cafe.ask(id, "ring")
			return
		"book":
			_book(h, rec)
			return
		"ice":
			_ice(h, p)
			return
	var item := player.held_item
	var tray := on_tray() if item == CafeData.TRAY else []
	var spot := CafePass.spot_at(p, hit)
	var list := CafePass.hot(p)
	var row: Dictionary = list[spot] if spot >= 0 else {}
	var news := ""
	if int(row.get("n", 0)) > 0:
		var for_who := _waiting_for(id, CafeMenu.key_of(row.item))
		news = "\n%s is waiting for this" % for_who if not for_who.is_empty() else ""
		if news.is_empty() and not String(cafe.caught.on_pass(p)[spot]).is_empty():
			news = "\n" + _first_big(cafe.caught.on_pass(p)[spot])
		var full := item == CafeData.TRAY and tray.size() >= tray_room()
		h.prompt = "The tray is full" if full else "E  Take %s  %s" % [Cookbook.name_of(row.item).to_lower(), STARS.repeat(CafeMenu.stars(row.item))]
		if item in CafeData.TRIMS and String(row.trim).is_empty():
			h.prompt += "    LMB  Dress it with %s" % Items.name_of(item).to_lower()
			if Controls.tapped("reel"):
				_exchange(p.id, "serve", "trim", item, spot)
				return
		if Controls.tapped("interact") and not full:
			_exchange(p.id, "take", "pass", row.item, spot)
			return
	var put: String = tray.back() if not tray.is_empty() else item
	if not CafeMenu.key_of(put).is_empty():
		var cut: String = CafePass.portions(put)[0]
		if CafePass.spot_for(p, cut, Cafe.my_key()) < 0 and int(row.get("n", 0)) <= 0:
			h.prompt = "The pass is full"
		else:
			h.prompt += ("    " if h.prompt else "") + ("LMB  Put %s on the pass" if tray.is_empty() else "LMB  Put back %s") % Cookbook.name_of(put).to_lower()
			if Controls.tapped("reel"):
				_exchange(p.id, "serve", "pass", put, spot)
				if not tray.is_empty():
					_off_tray(put)
	elif h.prompt.is_empty():
		h.prompt = "Plates stay warm here"
	h.prompt += news


static func _first_big(words: String) -> String:
	return words.left(1).to_upper() + words.substr(1)


func _waiting_for(id: int, dish: String) -> String:
	var names := PackedStringArray()
	for v: Dictionary in cafe.of_place(id):
		if v.phase == "waiting" and v.dish == dish:
			names.append(CafePeople.name_of(v.who))
	return names[0] if names.size() == 1 else ("%s and %d more" % [names[0], names.size() - 1] if names.size() > 1 else "")


## The till: what's yours in it, and how the day went in a few words.
func _till(h: Hands, id: int, rec: Dictionary) -> void:
	if rec.is_empty():
		h.prompt = "Put it near your restaurant sign"
		return
	var mine := int(rec.share.get(Cafe.my_key(), 0))
	h.prompt = "E  Take $%d" % mine if mine > 0 else ("The till is empty" if Cafe.in_till(rec) == 0 else "$%d for the others" % Cafe.in_till(rec))
	var things: bool = not rec.returns.is_empty()
	if things:
		h.prompt += "    RMB  Take what guests left for you"
	if not rec.staff.is_empty() and mine > 0:
		h.prompt += "\nYour helpers are paid from it at night"
	elif int(rec.today.guests) > 0:
		h.prompt += "\n%d guest%s today" % [rec.today.guests, "" if int(rec.today.guests) == 1 else "s"]
	if Controls.tapped("interact") and mine > 0:
		cafe.ask(id, "till")
	elif things and Controls.tapped("pick_piece"):
		if Save.room_for(rec.returns):
			cafe.ask(id, "back")
		else:
			h._say("Your pack is full")


func _book(h: Hands, rec: Dictionary) -> void:
	var who: Array = rec.get("book", {}).keys()
	if who.is_empty():
		h.prompt = "The guest book. Everybody who eats here gets a page"
		return
	h.keys = "RMB  Turn the page"
	who.sort_custom(func(a: String, b: String) -> bool: return int(rec.book[a][0]) > int(rec.book[b][0]) if rec.book[a][0] != rec.book[b][0] else a < b)
	if Controls.tapped("pick_piece"):
		page += 1
		Sfx.play("brush", -12.0, 1.5)
	var one: String = who[posmod(page, who.size())]
	var row: Array = rec.book[one]
	h.prompt = "%s likes %s" % [CafePeople.name_of(one), CafePeople.likes(one)]
	if int(row[1]) >= 4 or int(row[0]) >= 3:
		h.prompt += ", and loves %s" % CafeMenu.title(CafePeople.taste(one).best).to_lower()


## Cold plates: fresh things on ice, with no fire at all.
func _ice(h: Hands, p: Base.Piece) -> void:
	var list: Array = p.data.get("cold", [])
	var item := h.player.held_item
	var out := CafePass.chilled_item(p)
	if not out.is_empty():
		h.prompt = "E  Take %s  %s" % [Cookbook.name_of(out).to_lower(), STARS.repeat(CafeMenu.stars(out))]
	elif not list.is_empty():
		h.prompt = "E  Take the %s back" % Cookbook.name_of(list[-1].id).to_lower()
	else:
		h.prompt = "Ice, for cold plates"
	if not out.is_empty():
		h.keys = "X  Take the %s back" % Cookbook.name_of(list[-1].id).to_lower()
		if Controls.tapped("take_down"):
			_exchange(p.id, "take", "slab", str(list[-1].id), 0)
			return
	if CafePass.can_chill(item) and list.size() < CafePass.COLD_MOST:
		h.keys = "LMB  Put %s on the ice" % Cookbook.name_of(item).to_lower() + ("    " + h.keys if not h.keys.is_empty() else "")
		if Controls.tapped("reel"):
			_exchange(p.id, "serve", "slab", item, 0)
			return
	if Controls.tapped("interact") and not list.is_empty():
		_exchange(p.id, "take", "slab", out if not out.is_empty() else str(list[-1].id), 0)


## Whole fish are cleaned and laid on ice, so whoever cooks here can use them.
func _icebox(h: Hands, p: Base.Piece) -> void:
	var name_ := "Icebox" if p.kind == CafeData.ICEBOX else "Big fridge"
	h.prompt = "E  %s%s" % [name_, PackOrder.chest_words(p)]
	var item := h.player.held_item
	var fish := item if item.begins_with("catch:") else ""
	if fish.is_empty() and (h.player.held in ["hand", "rod"]) and not Save.bag.is_empty():
		var small: Dictionary = Save.bag[0]
		for f: Dictionary in Save.bag:
			if int(f.value) < int(small.value):
				small = f
		fish = "catch:" + str(FishDB.get_species(int(small.species)).get("id", ""))
	if not fish.is_empty() and Items.LIST.has(Cookbook.chopped(fish)):
		h.keys = "LMB  Put a %s on ice" % Cookbook.name_of(fish).to_lower()
		if Controls.tapped("reel"):
			var cut := Cookbook.chopped(fish)
			if Base.store_put(p.data.get("items", {}), {cut: 1}, Base.room_in(p)).is_empty():
				h._say("The %s is full" % name_.to_lower())
			elif Save.take({Cookbook.pack_id(fish): 1}, []):
				cafe.world.base.ask(p.id, "put", {"paid": {cut: 1}})
				Sfx.play_at("plop", p.pos, -8.0, 1.3)
				h.player.swing()
	if Controls.tapped("interact"):
		h.wants_panel.emit("chest", p.id)


## Ringing the hand bell calls a boat over.
func ring_held(h: Hands) -> bool:
	if h.player.held_item != CafeData.BELL:
		return false
	var ship := cafe.world.shipyard.aboard(h.player.id)
	var id := _nearest(h.player.global_position)
	if ship != null:
		id = CocoThings.number(ship.id, ship.cabin.sign_id) if ship.cabin != null and ship.cabin.sign_id > 0 else 0
	if id == 0 or cafe.sign_at(id).distance_to(h.player.global_position) > CafeData.REACH + 3.0:
		return false
	h.keys = "LMB  Ring for a boat"
	if Controls.tapped("reel"):
		h.player.swing()
		cafe.ask(id, "call")
		return true
	return false
