class_name StockBoard
extends RefCounted
## The wanted board, on the host: up to four notes with what the kitchen is short of. It writes
## them itself from today's menu, you can pin one, and whoever brings a thing is paid from the till.
## Nothing is made here: what somebody gets is taken from the shares in the till, and what the till
## can't pay yet is written down and paid first thing when it can.
##
##   rec.wanted     [{id, n, by, name}]   by: who pinned it, "" for the kitchen's own
##   rec.wanted_off {id: day}             taken off by hand, for today
##   rec.owed       {player: coins}       for things brought while the till was empty
##   rec.debt       {id: n}               left the kitchen's chests and wasn't cooked
##
## The debt is what keeps a tomato from being paid for twice: take one out of the chest, bring it to
## the board, and it's only been put back. What goes in a pan pays the debt off. Fish are simpler: they
## lie in the icebox cleaned, and the board only takes whole ones.

const LOOK := 2.0
const DEBT_MOST := 12

var stock: CafeStock
var _left := 0.0
var _had := {}                     # sign id: {chests, items}, the last look into the chests
var _told := {}                    # sign id: Clock.now of the last line at the side
var _news := {}                    # sign id: ids nobody has been told about yet


func reset() -> void:
	_left = 0.0
	_had.clear()
	_told.clear()
	_news.clear()


func tick(delta: float) -> void:
	for id: int in stock.cafe.places:
		pay_owed(id)
	_left -= delta
	if _left > 0.0:
		return
	_left = LOOK
	for id: int in stock.cafe.places:
		var s := stock.cafe.site(id)
		var rec: Dictionary = stock.cafe.places[id]
		if s == null or stock.board_of(s) == null:
			_had.erase(id)
			if not rec.get("wanted", []).is_empty():
				rec["wanted"] = []
				stock.cafe.tell(id)
			continue
		watch(id, rec, s)
		_write(id, rec, s)
		_shout(id, rec, s)


# ------------------------------------------------------------------ the notes

static func note(rec: Dictionary, id: String) -> Dictionary:
	for row: Dictionary in rec.get("wanted", []):
		if row.id == id:
			return row
	return {}


## The note something out of a pack answers, or {}. Any honey will do for honey, any whole fish for
## "any fish".
static func note_for(rec: Dictionary, item: String) -> Dictionary:
	if Items.LIST.get(item, {}).has("ingredient") or Items.LIST.get(item, {}).has("dish"):
		return {}                          # cut food comes out of the kitchen
	var row := note(rec, Honey.plain(item))
	return row if not row.is_empty() or not item.begins_with("catch:") else note(rec, Baking.ANY_FISH)


func _write(id: int, rec: Dictionary, s: CafeSite) -> void:
	var was := str(rec.get("wanted", []))
	var list: Array = rec.get_or_add("wanted", [])
	var off: Dictionary = rec.get_or_add("wanted_off", {})
	for one: String in off.keys():
		if int(off[one]) != Clock.day():
			off.erase(one)
	var short := {}
	var order := StockNeeds.short(rec.menu, StockNeeds.stock(s)) if rec.open or int(rec.served) > 0 else []
	var party := StockNeeds.booked(stock.cafe.party, id)
	var for_party := party.map(func(row: Dictionary) -> String: return row.id)
	order = party + order.filter(func(row: Dictionary) -> bool: return not row.id in for_party)
	for row: Dictionary in order:
		short[row.id] = row
	for row: Dictionary in list.duplicate():
		if not String(row.by).is_empty():
			continue
		if short.has(row.id):
			row.n = short[row.id].n
		else:
			list.erase(row)
	# A party's notes take the place of the kitchen's own when the board is full.
	for one: String in for_party:
		if off.has(one) or not note(rec, one).is_empty() or list.size() < StockData.NOTES:
			continue
		var spare := list.filter(func(row: Dictionary) -> bool: return String(row.by).is_empty() and not row.id in for_party)
		if spare.is_empty():
			break
		list.erase(spare[-1])
		list.append({"id": one, "n": short[one].n, "by": "", "name": ""})
		_news.get_or_add(id, {})[one] = true
	for row: Dictionary in order:
		if list.size() >= StockData.NOTES:
			break
		# A note goes up when there's less than half of what the kitchen likes, not for every carrot.
		if off.has(row.id) or not note(rec, row.id).is_empty() or int(row.have) > int(row.n):
			continue
		list.append({"id": row.id, "n": row.n, "by": "", "name": ""})
		_news.get_or_add(id, {})[row.id] = true
	if str(list) != was:
		stock.cafe.tell(id)


## One line for everybody who's away from the kitchen, at most now and then.
func _shout(id: int, rec: Dictionary, s: CafeSite) -> void:
	var news: Dictionary = _news.get(id, {})
	for one: String in news.keys():
		if note(rec, one).is_empty():
			news.erase(one)
	if news.is_empty() or Clock.now < float(_told.get(id, -INF)) + StockData.TELL_GAP and Clock.now > float(_told.get(id, -INF)):
		return
	_told[id] = Clock.now
	var words := PackedStringArray()
	for one: String in news.keys().slice(0, 2):
		words.append(StockData.count_words(one, note(rec, one).n))
	_news.erase(id)
	var at := stock.out(id, s.sign_piece.pos)
	for peer: int in stock.cafe.world.players:
		if stock.cafe.world.isles.player_pos(stock.cafe.world.players[peer]).distance_to(at) > 9.0:
			stock._side.rpc_id(peer, "The kitchen needs %s" % " and ".join(words))


func pin(peer: int, id: int, rec: Dictionary, item: String) -> String:
	var one := Honey.plain(Items.LIST.get(item, {}).get("ingredient", item))
	if not pinnable(one):
		return "Only things a kitchen can use"
	var list: Array = rec.get_or_add("wanted", [])
	var row := note(rec, one)
	if not row.is_empty() and not String(row.by).is_empty():
		row.n = mini(int(row.n) + 1, StockData.PIN_MOST)
	else:
		if row.is_empty() and list.size() >= StockData.NOTES:
			# Your note is worth more than one the board wrote by itself.
			var last: int = list.rfind_custom(func(r: Dictionary) -> bool: return String(r.by).is_empty())
			if last < 0:
				return "The board is full. X takes a note off"
			list.remove_at(last)
		if row.is_empty():
			row = {"id": one, "n": StockData.PIN_FIRST}
			list.push_front(row)
		else:
			row.n = mini(int(row.n) + 1, StockData.PIN_MOST)
		row["by"] = Cafe.key_of(peer)
		row["name"] = Net.name_of(peer).left(16)
		_news.get_or_add(id, {})[one] = true
	rec.get_or_add("wanted_off", {}).erase(one)
	stock.cafe.tell(id)
	return ""


static func pinnable(id: String) -> bool:
	return Cookbook.fresh(id) or Cookbook.FUEL.has(id) or id in ["flour", "chocolate"] and Items.LIST.has(id)


func take_off(id: int, rec: Dictionary, one: String) -> String:
	var row := note(rec, one)
	if row.is_empty():
		return ""
	rec.wanted.erase(row)
	rec.get_or_add("wanted_off", {})[one] = Clock.day()
	stock.cafe.tell(id)
	return ""


# ------------------------------------------------------------------ bringing something

## One thing out of a pack into the icebox, through the kitchen's own receipt: a refused one goes
## straight back, and the same one never counts twice.
func bring(peer: int, p: Base.Piece, item: String, reply: Dictionary, fish: Dictionary) -> String:
	var id := stock.cafe.place_of(p)
	var rec: Dictionary = stock.cafe.places.get(id, {})
	var s := stock.cafe.site(id)
	if rec.is_empty() or s == null:
		return "Put the board near your restaurant sign"
	if item.begins_with("chopped_"):
		return "The board takes whole fish and vegetables"
	var row := note_for(rec, item)
	if row.is_empty():
		return "The kitchen has enough of that now"
	if item.begins_with("catch:") and stock.cafe.world.base.kitchen._checked_fish(item, fish).is_empty():
		return "Choose a fish from your pack"
	var put := Cookbook.chopped(item) if item.begins_with("catch:") else item
	if not Items.LIST.has(put):
		return "The kitchen can't use that"
	watch(id, rec, s)                          # what happened before this counts first
	if not stock.store(s, put, StockNeeds.larder(s, put)):
		return "There's no room in the icebox" if not StockNeeds.stores(s).is_empty() else "Put an icebox or a chest by the stove first"
	_added(id, Honey.plain(item))
	row.n = int(row.n) - 1
	if int(row.n) <= 0:
		rec.wanted.erase(row)
	reply.served = true
	var key := Cafe.key_of(peer)
	var debt: Dictionary = rec.get("debt", {})
	var back := int(debt.get(Honey.plain(item), 0)) > 0 and not item.begins_with("catch:")
	if back:
		_forgive(rec, Honey.plain(item), 1)
		reply.board = "Back in the kitchen"
	elif row.by == key:
		reply.board = "Your own note. It's in the icebox"
	else:
		var coins := StockData.pay(Honey.plain(item))
		var owed: Dictionary = rec.get_or_add("owed", {})
		owed[key] = int(owed.get(key, 0)) + coins
		if Cafe.in_till(rec) < coins:
			reply.board = "The till is empty. Your $%d come with the next guest" % coins
		pay_owed(id)
	stock.cafe.tell(id)
	return ""


## Everything the till owes for things people brought, from the shares in it: the owner's first,
## the others' next, and their own last. The sum in the till goes down by exactly what goes out.
func pay_owed(id: int) -> void:
	var rec: Dictionary = stock.cafe.places[id]
	var owed: Dictionary = rec.get("owed", {})
	if owed.is_empty() or rec.share.is_empty():
		return
	var cafe := stock.cafe
	for key: String in owed.keys():
		var due := int(owed[key])
		var keys: Array = rec.share.keys()
		var rank := func(k: String) -> int: return 2 if k == key else (0 if k == rec.owner else 1)
		keys.sort_custom(func(a: String, b: String) -> bool: return rank.call(a) < rank.call(b))
		var paid := 0
		for from: String in keys:
			var part := mini(int(rec.share[from]), due - paid)
			rec.share[from] = int(rec.share[from]) - part
			paid += part
			if int(rec.share[from]) <= 0:
				rec.share.erase(from)
		if paid <= 0:
			continue
		if paid >= due:
			owed.erase(key)
		else:
			owed[key] = due - paid
		cafe.earned[key] = int(cafe.earned.get(key, 0)) + paid
		rec.today["brought"] = int(rec.today.get("brought", 0)) + paid
		for peer: int in cafe.world.players:
			if Cafe.key_of(peer) == key:
				cafe.pay_out(peer, "from the till")
		cafe.tell(id)


## For the sum at the end of the day.
static func day_words(today: Dictionary) -> String:
	var n := int(today.get("brought", 0))
	return ", $%d to whoever brought things" % n if n > 0 else ""


# ------------------------------------------------------------------ what left the kitchen

## A look into the chests. What went out is remembered until it comes back or is eaten.
func watch(id: int, rec: Dictionary, s: CafeSite) -> void:
	var chests: Array = StockNeeds.stores(s).map(func(p: Base.Piece) -> int: return p.id)
	var now := StockNeeds.stock(s)
	var had: Dictionary = _had.get(id, {})
	_had[id] = {"chests": chests, "items": now}
	if had.is_empty() or had.chests != chests:
		return                                 # a chest came or went: start again from here
	var debt: Dictionary = rec.get_or_add("debt", {})
	for one: String in had.items:
		var out := int(had.items[one]) - int(now.get(one, 0))
		if out > 0 and pinnable(one) and not one.begins_with("catch:"):
			debt[one] = mini(int(debt.get(one, 0)) + out, DEBT_MOST)
			if not note(rec, one).is_empty():
				stock.cafe.tell(id)
	for one: String in now:
		var more := int(now[one]) - int(had.items.get(one, 0))
		if more > 0:
			_forgive(rec, one, more)


func _added(id: int, one: String) -> void:
	if _had.has(id):
		_had[id].items[one] = int(_had[id].items.get(one, 0)) + 1


static func _forgive(rec: Dictionary, one: String, n: int) -> void:
	var debt: Dictionary = rec.get("debt", {})
	if debt.has(one):
		debt[one] = int(debt[one]) - n
		if int(debt[one]) <= 0:
			debt.erase(one)


## Cooked, crafted or burned straight out of a chest: used up, not borrowed.
func used(chest: int, item: String, n: int) -> void:
	for id: int in _had:
		if chest in _had[id].chests:
			var one := StockNeeds.plain(item)
			_had[id].items[one] = maxi(0, int(_had[id].items.get(one, 0)) - n)


## Something a player took from a chest went in a pan, a pot, a bowl or on a cold plate. It can't come
## back raw from there, so nobody has to bring it back.
func cooked(p: Base.Piece, action: String, lane: String, item: String, reply: Dictionary) -> void:
	var gone: Array = []
	if action == "load" and (lane == "bowl" or lane in KitchenRules.lanes(p.kind)) or lane == "scoop" and action == "serve" and ScoopData.flavour(item):       # or in the ice cream counter
		gone = [StockNeeds.plain(item)]
	elif lane == "slab" and action == "take" and reply.has("learn"):
		gone = CafeMenu.needs(reply.learn).map(Honey.plain)
	if gone.is_empty():
		return
	var rec: Dictionary = stock.cafe.places.get(stock.cafe.place_of(p), {})
	if rec.get("debt", {}).is_empty():
		return
	watch(stock.cafe.place_of(p), rec, stock.cafe.site(stock.cafe.place_of(p)))
	for one: String in gone:
		_forgive(rec, one, 1)
