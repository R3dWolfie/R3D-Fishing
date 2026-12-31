class_name CafeStock
extends Node3D
## Where the food comes from. Keeps the three together that know about each other: the board says
## what's needed (stock_board.gd), the fisher looks at it before casting (stock_fisher.gd), and the
## market boat brings some of it (stock_market.gd). The restaurant itself only knows this node.

signal side(words: String)         # one line at the side of the screen

const NOT_ABOARD := "That's for a restaurant that stays in one place"

var cafe: Cafe
var fisher := StockFisher.new()
var board := StockBoard.new()
var market := StockMarket.new()
var room := StockRoom.new()
var hands := StockHands.new()
var view := StockView.new()
var boat := {}                     # what everybody else knows of the market boat

var _boards := {}                  # sign id: [layout, piece id of the wanted board]
var _asked := {}                   # sign id: [Clock.now, {id: true}]


func _ready() -> void:
	fisher.stock = self
	fisher.spots.world = cafe.world
	fisher.spots.walk = cafe.world.neighbours.walk
	board.stock = self
	market.stock = self
	room.stock = self
	hands.stock = self
	view.stock = self
	view.name = "View"
	add_child(view)


func reset() -> void:
	fisher.reset()
	board.reset()
	market.reset()
	room.reset()
	boat = {}
	_boards.clear()
	_asked.clear()
	view.reset()


## A spot of this restaurant out in the world. The same thing on land; on a ship it's the ship's own
## space, and this is the one place that has to know.
func out(_id: int, at: Vector3) -> Vector3:
	return at


## A restaurant on a ship. Nobody fishes for it and no market boat finds it: it's never where it was.
static func aboard(id: int) -> bool:
	return id < 0


# ------------------------------------------------------------------ the host

func tick(delta: float) -> void:
	board.tick(delta)
	fisher.tick(delta)
	market.tick(delta)


func save_state() -> Dictionary:
	return {"market": market.save_state()}


func load_state(data: Dictionary) -> void:
	market.load_state(data.get("market", {}))
	if not market.boat.is_empty():
		_boat(market.public())


func send_to(peer: int) -> void:
	if not market.boat.is_empty():
		_boat.rpc_id(peer, market.public())


## The wanted board of a restaurant, null without one.
func board_of(s: CafeSite) -> Base.Piece:
	var id := s.sign_piece.id
	var row: Array = _boards.get(id, [])
	if row.is_empty() or int(row[0]) != s.layout:
		var found := 0
		for p: Base.Piece in s.rooms.kinds.get(StockData.BOARD, []):
			if CafeSite.owner_of(p.pos, cafe.signs()) == id and (found == 0 or p.id < found):
				found = p.id
		row = [s.layout, found]
		_boards[id] = row
	return s.base.pieces.get(row[1])


## What the kitchen is asking for: the notes on the board, or what the menu lacks where there's none.
func asked_for(id: int, s: CafeSite) -> Dictionary:
	var had: Array = _asked.get(id, [])
	if not had.is_empty() and absf(Clock.now - float(had[0])) < 2.0:
		return had[1]
	var rec: Dictionary = cafe.places.get(id, {})
	var out_ := {}
	if board_of(s) != null:
		for row: Dictionary in rec.get("wanted", []):
			out_[row.id] = true
	if out_.is_empty():
		for row: Dictionary in StockNeeds.short(rec.get("menu", []), StockNeeds.stock(s)):
			out_[row.id] = true
	_asked[id] = [Clock.now, out_]
	return out_


## One thing into a chest. The host's own hand, so no receipt.
func store(_s: CafeSite, item: String, p: Base.Piece) -> bool:
	if p == null:
		return false
	var after := Base.store_put(p.data.get("items", {}), {item: 1}, Base.CHEST_SLOTS)
	if after.is_empty():
		return false
	p.data["items"] = after
	cafe.world.base._tell(p)
	return true


## The kitchen's exchange asks here for our two lanes: is the player close enough?
func near(who: Player, p: Base.Piece, lane: String, spot: int) -> bool:
	if lane == "wanted":
		return p.kind == StockData.BOARD and cafe._by(who, p.pos + Vector3.UP * 1.1)
	if market.boat.is_empty() or spot < 0 or spot >= market.boat.goods.size():
		return false
	return cafe._by(who, StockLooks.good_at(market.boat, spot), StockData.MARKET_REACH)


func apply(peer: int, p: Base.Piece, action: String, lane: String, item: String, spot: int, reply: Dictionary, fish: Dictionary) -> String:
	if lane == "wanted":
		return board.bring(peer, p, item, reply, fish) if action == "serve" else "Look at a note"
	return market.buy(item, spot, reply) if action == "take" else "Look at what you'd like"


## On the player's own computer, when the kitchen's answer is there: what it cost, and a word about it.
func answered(reply: Dictionary) -> void:
	if reply.has("cost"):
		Save.money = maxi(0, Save.money - int(reply.cost))
		Sfx.play("coin", -7.0, 0.9)
	if reply.has("board"):
		cafe.world.base.said.emit(reply.board)


## Asked at the board: pin a note or take one off. Also a word with whoever rowed over.
func act(peer: int, who: Player, id: int, what: String, data: Dictionary) -> String:
	if what == "greet":
		if market.boat.is_empty() or not cafe._by(who, StockLooks.seller_at(market.boat), 6.4):
			return ""
		_seller_says.rpc(market.hello())
		return ""
	var rec: Dictionary = cafe.places.get(id, {})
	var s := cafe.site(id)
	if rec.is_empty() or s == null:
		return "Put the board near your restaurant sign"
	var p := board_of(s)
	if p == null or not cafe._by(who, p.pos + Vector3.UP * 1.1):
		return "Come closer to the board"
	var item: Variant = data.get("item")
	if item is not String or item.length() > 48:
		return ""
	if what == "unpin":
		_pinned.rpc(p.id)
		return board.take_off(id, rec, item)
	if who.held_item != item and not (item as String).begins_with("catch:"):
		return "Hold it in your paws"
	var why := board.pin(peer, id, rec, item)
	if why.is_empty():
		_pinned.rpc(p.id)
	return why


# ------------------------------------------------------------------ what everybody hears

@rpc("authority", "reliable", "call_local")
func _boat(row: Dictionary) -> void:
	var was := boat
	boat = row
	view.boat_changed(was, row)


@rpc("authority", "reliable", "call_local")
func _bell() -> void:
	view.bell()


@rpc("authority", "reliable", "call_local")
func _seller_says(words: String) -> void:
	view.seller_says(words)


@rpc("authority", "reliable", "call_local")
func _side(words: String) -> void:
	side.emit(words)


@rpc("authority", "unreliable", "call_local")
func _pinned(piece: int) -> void:
	view.pinned(piece)


@rpc("authority", "unreliable", "call_local")
func _plop(home: int) -> void:
	view.plop(home)


func view_plop(home: int) -> void:
	_plop.rpc(home)


## Is this fish on a wanted board anywhere? For the mark in the fish log.
func on_a_note(species: int) -> bool:
	var id := "catch:" + str(FishDB.get_species(species).id)
	for rec: Dictionary in cafe.places.values():
		if not StockBoard.note(rec, id).is_empty():
			return true
	return false
