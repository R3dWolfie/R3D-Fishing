class_name OwnBook
extends Node
## The world's cookbook for dishes people thought of themselves: a dozen pages, each with its
## name and who thought of it. The first time a mix comes off the fire it writes itself in, and
## from then on everybody here can cook it from the card. Only a full book asks for anything:
## hold the new dish and say which page it takes.

signal changed

const PAGES := 12
const ASK_GAP := 0.25

var kitchen: Kitchen
var page := ""                      # what this player is looking at in the window
var stove := 0                      # the stove whose card they came from, 0 for none
var _next := 1
var _asked := {}
var _watched: Panels                # the windows that draw us


func reset() -> void:
	for key: String in OwnDish.pages.keys():
		OwnDish.pages.erase(key)
		OwnDish.rename(key)
	_next = 1
	_asked.clear()
	page = ""


static func keys() -> Array:
	var out := OwnDish.pages.keys()
	out.sort_custom(func(a: String, b: String) -> bool: return int(OwnDish.pages[a].n) < int(OwnDish.pages[b].n))
	return out


## The ones a stove, a bowl or the ice can make.
static func from(vessels: Array) -> Array:
	return keys().filter(func(key: String) -> bool: return OwnDish.vessel(key) in vessels)


# ------------------------------------------------------------------ keeping it

func save_state() -> Dictionary:
	return OwnDish.pages.duplicate(true)


func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	for key: Variant in data:
		var row: Variant = data[key]
		if OwnDish.pages.size() < PAGES and OwnDish.is_key(key) and row is Dictionary:
			OwnDish.pages[key] = {"name": CafeData.tidy_name(row.get("name", ""), OwnDish.NAME_MOST), "by": str(row.get("by", "")).left(16), "key": str(row.get("key", "")), "n": int(row.get("n", 0))}
			_next = maxi(_next, int(row.get("n", 0)) + 1)
			OwnDish._learn_key(key)
			OwnDish.rename(key)


func send_to(peer: int) -> void:
	_book.rpc_id(peer, OwnDish.pages)


@rpc("authority", "reliable", "call_local")
func _book(all: Dictionary) -> void:
	if not multiplayer.is_server():
		load_state(all)


@rpc("authority", "reliable", "call_local")
func _page(key: String, row: Dictionary) -> void:
	if not multiplayer.is_server() and OwnDish.is_key(key):
		if row.is_empty():
			OwnDish.pages.erase(key)
		else:
			OwnDish.pages[key] = row
	OwnDish._learn_key(key)
	OwnDish.rename(key)
	CafeMenu.forget()
	for id: int in kitchen.stoves:
		if kitchen.base.pieces.has(id) and kitchen.base.pieces[id].data.get("card", "") == key:
			KitchenLooks.dress(kitchen.base, kitchen.base.pieces[id])       # the card over the stove
	changed.emit()


## An open page is drawn again when the book changes.
func watch(panels: Panels) -> void:
	if _watched != panels:
		_watched = panels
		changed.connect(func() -> void:
			if panels.kind == OwnPage.KIND:
				panels._stale = true)


# ------------------------------------------------------------------ on the host

## A mix came off the fire for somebody. A new one gets a page, when there's a free one.
func made(peer: int, key: String) -> void:
	if not OwnDish.is_key(key) or OwnDish.pages.has(key):
		return
	if OwnDish.pages.size() >= PAGES:
		_full.rpc_id(peer, key)
		return
	_write(peer, key)


func _write(peer: int, key: String) -> void:
	var by := Net.name_of(peer).left(16)
	OwnDish.pages[key] = {"name": "", "by": by, "key": Cafe.key_of(peer), "n": _next}
	_next += 1
	_page.rpc(key, OwnDish.pages[key])
	_news.rpc(key, by, peer)


## Pages belong to whoever thought of them, as long as they're here. The host can tidy up.
func may(peer: int, key: String) -> bool:
	var row: Dictionary = OwnDish.pages.get(key, {})
	if row.is_empty():
		return false
	if peer == 1 or row.key == Cafe.key_of(peer):
		return true
	return not kitchen.base.world.players.keys().any(func(other: int) -> bool: return Cafe.key_of(other) == row.key)


func ask(what: String, key: String, more := "") -> void:
	_ask.rpc_id(1, what, key, more)


@rpc("any_peer", "reliable", "call_local")
func _ask(what: String, key: String, more: String) -> void:
	if not multiplayer.is_server() or not Net.active or what.length() > 8 or key.length() > 64 or more.length() > 80 or not OwnDish.is_key(key):
		return
	var peer := Net.sender()
	var who: Player = kitchen.base.world.players.get(peer)
	var now := kitchen._arrival()
	if who == null or who.asleep or Cafe.key_of(peer).is_empty() or now >= float(_asked.get(peer, -9.0)) and now < float(_asked.get(peer, -9.0)) + ASK_GAP:
		return
	_asked[peer] = now
	var why := _do(peer, who, what, key, more)
	if not why.is_empty():
		_say.rpc_id(peer, why)


func _do(peer: int, who: Player, what: String, key: String, more: String) -> String:
	match what:
		"name":
			if not OwnDish.pages.has(key):
				return "That dish isn't in the cookbook"
			if not may(peer, key):
				return "%s thought of this one. The name is theirs" % OwnDish.pages[key].by
			OwnDish.pages[key].name = CafeData.tidy_name(more, OwnDish.NAME_MOST)
			_page.rpc(key, OwnDish.pages[key])
		"write":
			# A dish that isn't in this book yet: held in the paws, so it's a real one.
			if OwnDish.pages.has(key):
				return ""
			if OwnDish.key_in(who.held_item) != key:
				return "Hold the dish in your paws"
			if OwnDish.pages.size() >= PAGES:
				if not OwnDish.pages.has(more):
					return "The cookbook is full. Pick the page it takes"
				if not may(peer, more):
					return "%s thought of that one. Pick another page" % OwnDish.pages[more].by
				_let_go(more)
			_write(peer, key)
	return ""


## Its page goes, and so does its line on any menu. Plates of it stay what they are.
func _let_go(key: String) -> void:
	OwnDish.pages.erase(key)
	_page.rpc(key, {})
	var cafe := kitchen.base.world.cafe
	for id: int in cafe.places:
		var rec: Dictionary = cafe.places[id]
		var left: Array = rec.menu.filter(func(line: Dictionary) -> bool: return line.dish != key)
		if left.size() != rec.menu.size() and not left.is_empty():
			rec.menu = left
			cafe.tell(id)


# ------------------------------------------------------------------ what people hear

@rpc("authority", "reliable", "call_local")
func _say(words: String) -> void:
	kitchen.base.said.emit(words)


@rpc("authority", "reliable", "call_local")
func _full(key: String) -> void:
	kitchen.base.said.emit("%s is new, and the cookbook is full\nRMB with it in your paws picks the page it takes" % OwnDish.title(key))


@rpc("authority", "reliable", "call_local")
func _news(key: String, by: String, peer: int) -> void:
	if Net.dedicated or kitchen.base.world.me == null:
		return
	if peer == Net.my_id():
		kitchen.base.world.cafe.told.emit("You thought of a dish: %s\nIt's in the cookbook. %s gives it a name of your own" % [OwnDish.title(key).to_lower(), Controls.key("pick_piece")])
		Sfx.play("jingle", -9.0, 1.2)
	else:
		kitchen.base.said.emit("%s thought of a new dish: %s" % [by, OwnDish.title(key).to_lower()])


# ------------------------------------------------------------------ in the paws

## The right mouse button has choices for what you hold: here its page. True when it was used.
func held(h: Hands) -> bool:
	var key := OwnDish.key_in(h.player.held_item)
	if key.is_empty() or not Cookbook.serving(h.player.held_item) or not Controls.tapped("pick_piece"):
		return false
	page = key
	stove = 0
	h.wants_panel.emit(OwnPage.KIND, 0)
	return true


static func keys_for(item: String) -> String:
	var key := OwnDish.key_in(item)
	if key.is_empty() or not Cookbook.serving(item):
		return ""
	return "LMB  Eat or serve at a table    RMB  " + ("Its page" if OwnDish.pages.has(key) else "Write it down")


## E at the card over a stove.
func open_at(h: Hands, p: Base.Piece) -> void:
	var card: String = p.data.get("card", "")
	page = card if OwnDish.pages.has(card) else (keys()[0] if not keys().is_empty() else "")
	stove = p.id
	h.wants_panel.emit(OwnPage.KIND, 0)
