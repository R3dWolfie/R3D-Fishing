class_name StockNeeds
## What today's menu needs, against what lies in the icebox and the chests round the kitchen. The
## same sums on every computer, because everybody has the chests. The host uses them for the wanted
## board, the fisher and the market boat; the sign says them in one line.


## Where the kitchen is: the first stove, or whatever there is to cook on.
static func kitchen(s: CafeSite) -> Vector3:
	if not s.stoves.is_empty():
		return s.stoves[0].pos
	if s.counter != null:
		return s.counter.pos
	return s.cooks[0].pos if not s.cooks.is_empty() else s.sign_piece.pos


## The chests a cook here takes from.
static func stores(s: CafeSite) -> Array:
	if CafeStock.aboard(s.sign_piece.id):
		return []                          # a ship's chests stand in its own space: nothing to look into yet
	return s.base.chests_near(kitchen(s))


## Everything in them, as what it is: a cut carrot counts as a carrot, every honey as honey.
static func stock(s: CafeSite) -> Dictionary:
	var out := {}
	for p: Base.Piece in stores(s):
		var items: Dictionary = p.data.get("items", {})
		for item: String in items:
			var id := plain(item)
			out[id] = int(out.get(id, 0)) + int(items[item])
	return out


static func plain(item: String) -> String:
	return Honey.plain(Items.LIST.get(item, {}).get("ingredient", item))


## Things a dish takes that somebody could bring: not soup in a loaf, and not what a campfire
## takes from your tackle box.
static func countable(id: String) -> bool:
	return id == Baking.ANY_FISH or Cookbook.fresh(id) or Items.LIST.has(id) and not id in ["soup"] and not id.begins_with("bake:") and not id.begins_with("fish:")


## What a kitchen with this menu likes to have in the house.
static func likes(menu: Array) -> Dictionary:
	var out := {}
	for i in menu.size():
		var dish: String = menu[i].dish
		var n := 2 if dish.begins_with("bake:") else StockData.PORTIONS + int(i == 0 and menu.size() > 1)
		for need: String in CafeMenu.needs(dish):
			var id := need if need == Baking.ANY_FISH else Honey.plain(need)
			if countable(id):
				out[id] = mini(int(out.get(id, 0)) + n, StockData.NOTE_MOST)
	return out


static func fish_count(have: Dictionary) -> int:
	var n := 0
	for id: String in have:
		if id.begins_with("catch:"):
			n += int(have[id])
	return n


## What's missing, the worst first: [{id, n, have}].
static func short(menu: Array, have: Dictionary) -> Array:
	var out: Array = []
	var want := likes(menu)
	for id: String in want:
		var n := fish_count(have) if id == Baking.ANY_FISH else int(have.get(id, 0))
		if n < int(want[id]):
			out.append({"id": id, "n": int(want[id]) - n, "have": n})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.have < b.have if a.have != b.have else (a.n > b.n if a.n != b.n else a.id < b.id))
	return out


## What a booked party still needs, as rows like short()'s. They go on the board first.
static func booked(party: CafeParty, sign_id: int) -> Array:
	var out: Array = []
	var things: Dictionary = party.needs(sign_id).things
	for raw: String in things:
		var id := Baking.ANY_FISH if raw == "fish:any" else Honey.plain(raw)
		if countable(id):
			out.append({"id": id, "n": mini(int(things[raw]), StockData.NOTE_MOST), "have": 0})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.n > b.n if a.n != b.n else a.id < b.id)
	return out


## One line about the kitchen for the sign. "" when there's no chest or icebox to look into.
static func line(menu: Array, s: CafeSite) -> String:
	if s == null or menu.is_empty() or stores(s).is_empty() or likes(menu).is_empty():
		return ""
	var gone := short(menu, stock(s)).filter(func(row: Dictionary) -> bool: return int(row.have) <= 0)
	return "Enough for today" if gone.is_empty() else "Short of %s" % StockData.list_words(gone.map(func(row: Dictionary) -> String: return row.id))


## Where food goes: the icebox first, then a chest whose sign asks for this, then one that holds
## some already, then any with room. null when nothing has.
static func larder(s: CafeSite, item := "", n := 1) -> Base.Piece:
	var best: Base.Piece
	var most := -1
	for p: Base.Piece in stores(s):
		var items: Dictionary = p.data.get("items", {})
		if not item.is_empty() and Base.store_put(items, {item: n}, Base.room_in(p)).is_empty():
			continue
		var sign := str(p.data.get("wants", ""))
		var score := 8 if BigFridge.is_icebox(p.kind) else (6 if sign == item and not item.is_empty() else (4 if items.has(item) else (0 if not sign.is_empty() else 2)))
		if score > most:
			most = score
			best = p
	return best


## The icebox, or a chest where cleaned fish are at home. A fisher only empties the bucket there.
static func fish_box(s: CafeSite, item := "") -> Base.Piece:
	var best: Base.Piece
	for p: Base.Piece in stores(s):
		var items: Dictionary = p.data.get("items", {})
		var home: bool = BigFridge.is_icebox(p.kind) or str(p.data.get("wants", "")).begins_with("chopped_") or items.keys().any(func(id: String) -> bool: return String(Items.LIST.get(id, {}).get("ingredient", "")).begins_with("catch:"))
		if not home or not item.is_empty() and Base.store_put(items, {item: 1}, Base.room_in(p)).is_empty():
			continue
		if best == null or BigFridge.is_icebox(p.kind) and not BigFridge.is_icebox(best.kind):
			best = p
	return best
