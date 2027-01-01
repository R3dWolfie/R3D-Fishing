class_name PrintShopHands
extends RefCounted
## Paws at the counter of the print shop. A click puts down what you hold, E takes what you look at or opens the orders.

const TIGHT := 0.94
const GUEST_REACH := 4.6

var shop: PrintShop


func _exchange(p: Base.Piece, action: String, lane: String, item: String, spot: int) -> void:
	PrintLooks.learn(item)
	shop.world.base.kitchen.exchange(p, action, lane, item, spot)
	shop.world.me.swing()


## True when what we look at used the keys: somebody who came for a print.
func people(h: Hands) -> bool:
	var p := h.player
	if shop.visits.is_empty() or p.swimming or p.sitting:
		return false
	var piece: Base.Piece = null
	if h._piece_hit.get("collider") != null and h._piece_hit.collider.has_meta("piece"):
		piece = shop.world.base.pieces.get(h._piece_hit.collider.get_meta("piece"))
	if piece != null and piece.kind in [PrintData.COUNTER, ClawData.KIND]:
		return false                         # with our eyes on the counter it's about the counter
	var held := p.held_item if PrintData.is_one(p.held_item) else ""
	var best := {}
	var most := TIGHT
	for v: Dictionary in shop.visits.values():
		if v.phase in ["rowing", "out"]:
			continue
		var d := shop.world.cafe.hands._look(p, shop.head_of(v) - Vector3.UP * 0.2, GUEST_REACH)
		if d > TIGHT and not held.is_empty() and PrintShopData.fits(held, shop.slip_of(v)):
			d += 0.03
		if d > most:
			most = d
			best = v
	if best.is_empty():
		return false
	var name_ := CafePeople.name_of(best.who)
	var slip := shop.slip_of(best) if String(best.got).is_empty() else {}
	h.keys = ""
	if not slip.is_empty() and not held.is_empty():
		h.prompt = "LMB  Hand it to %s" % name_
		if not PrintShopData.fits(held, slip):
			h.prompt += "\nThey asked for %s" % PrintData.words(slip.model, slip.colors)
		var at: Base.Piece = shop.world.base.pieces.get(best.shop)
		if Controls.tapped("reel") and at != null:
			_exchange(at, "serve", "pr_give", held, best.id)
		return true
	h.prompt = "%s would like %s\nE  Say hello" % [name_, PrintData.words(slip.model, slip.colors)] if not slip.is_empty() else "E  Say hello to %s" % name_
	if Controls.tapped("interact"):
		shop.ask("hello", best.id)
	return true


## The place on the shelf we look at, -1 for none.
static func spot_at(p: Player, piece: Base.Piece) -> int:
	var best := 0.985
	var out := -1
	var dir := p.look_basis() * Vector3.FORWARD
	for i in PrintShopData.SHELF:
		var d := dir.dot((piece.node.to_global(PrintCounter.spot(i) + Vector3.UP * 0.12) - p.eye()).normalized())
		if d > best:
			best = d
			out = i
	return out


## True when the counter used the keys. With a brush, a bucket or a piece on the hammer it doesn't.
func piece(h: Hands, p: Base.Piece) -> bool:
	if h.player.held == "hammer" and not Controls.tapped("interact") or h.player.held in ["brush", "bucket", "paper_roller"]:
		return false
	var go := Controls.tapped("interact")
	var held := h.player.held_item if PrintData.is_one(h.player.held_item) else ""
	var list := PrintShopData.shelf(p)
	var spot := spot_at(h.player, p)
	var there: String = list[spot].get("item", "") if spot >= 0 else ""
	h.keys = ""
	if not held.is_empty():
		var boxed := PrintShopData.fits(held, PrintShopData.big(p)) and not PrintShopData.big_full(p)
		h.prompt = h.put_line("Put it on the shelf", true) if PrintShopData.free_place(p) >= 0 else "The shelf is full"
		h.prompt += "\nE  Put it in the box, %d of %d" % [PrintShopData.big(p).got.size() + 1, PrintShopData.big(p).n] if boxed else "\n" + PrintShopData.upper(_for_whom(p, held))
		if go and boxed:
			_exchange(p, "serve", "pr_box", held, 0)
		elif PrintShopData.free_place(p) >= 0 and h.puts_in(go and not boxed):
			_exchange(p, "serve", "pr_shelf", held, spot if spot >= 0 and there.is_empty() else -1)
		return true
	if not there.is_empty():
		h.prompt = "E  Take the %s  %s\n%s" % [Items.name_of(there).to_lower(), "★".repeat(PrintData.read(there).stars), _whose(list[spot], there)]
		if go:
			_exchange(p, "take", "pr_shelf", there, spot)
		return true
	h.prompt = "E  Orders\n" + words(p)
	if go:
		h.wants_panel.emit(PrintShopPage.KIND, p.id)
	return true


func _for_whom(p: Base.Piece, item: String) -> String:
	for s: Dictionary in PrintShopData.slips(p):
		if PrintShopData.fits(item, s):
			return "%s asked for it, $%d" % [CafePeople.name_of(s.who), PrintShopData.price(item)]
	return "nobody asked for it yet, somebody may like it"


func _whose(row: Dictionary, item: String) -> String:
	return "$%d%s" % [PrintShopData.price(item), "  ·  made by " + str(row.name) if not String(row.get("name", "")).is_empty() and shop.world.players.size() > 1 else ""]


## One line about how things stand.
func words(p: Base.Piece) -> String:
	var why := shop.quiet(p)
	if not why.is_empty():
		return why
	var slips := PrintShopData.slips(p)
	if PrintShopData.big_full(p):
		return "Somebody comes for the box"
	if slips.is_empty():
		return "Nobody has asked for anything yet"
	var first: Dictionary = slips[0]
	return "%s would like %s" % [CafePeople.name_of(first.who), PrintData.words(first.model, first.colors)]
