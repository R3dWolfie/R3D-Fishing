class_name StockHands
extends RefCounted
## A player's paws at the wanted board and at the market boat. Look at a note or at a lemon, press E;
## hold it for more. No window anywhere.

const TIGHT := 0.962
const FIRST_WAIT := 0.45           # E held this long means "more of it"
const NEXT_WAIT := 0.16

var stock: CafeStock
var _hold := 0.0
var _on := ""                      # what E went down on, so a held key never wanders to the next thing
var _short := {}                   # what the kitchen is short of, looked up now and then
var _short_at := 0


## True on the press, and again and again while E stays down on the same thing.
func _again(h: Hands, what: String) -> bool:
	if Controls.tapped("interact"):
		_on = what
		_hold = -FIRST_WAIT
		return true
	if not Controls.held("interact") or _on != what:
		if _on == what:
			_on = ""
		return false
	_hold += h.get_physics_process_delta_time()
	if _hold < 0.0 or Save.kitchen_payment.has(stock.cafe.world.isles.world_id):
		return false
	_hold = -NEXT_WAIT
	return true


# ------------------------------------------------------------------ the market boat

func market(h: Hands) -> bool:
	var boat := stock.boat
	if boat.is_empty() or boat.phase != "moored":
		return false
	var p := h.player
	if p.eye().distance_squared_to(boat.dock) > 8.0 ** 2:
		return false
	var best := TIGHT
	var at := -1
	for i in boat.goods.size():
		var d := stock.cafe.hands._look(p, StockLooks.good_at(boat, i), StockData.MARKET_REACH)
		if d > best:
			best = d
			at = i
	if at < 0:
		if stock.cafe.hands._look(p, StockLooks.seller_at(boat), 5.6) > 0.972:
			h.prompt = "E  Say hello to %s" % StockBasil.NAME
			if Controls.tapped("interact"):
				stock.cafe.ask(boat.place, "greet")
			return true
		return false
	stock.view.point_good(at)
	_good(h, boat, at)
	return true


func _good(h: Hands, boat: Dictionary, at: int) -> void:
	var row: Dictionary = boat.goods[at]
	var spice: bool = row.id == StockData.SPICE
	var one: String = "sunset spice" if spice else StockData.count_words(row.id, 1)
	if String(row.id).begins_with("catch:"):
		one += ", cleaned"
	if int(row.n) <= 0:
		h.prompt = "%s: sold out" % (one[0].to_upper() + one.substr(1))
		return
	if Save.money < int(row.price):
		h.prompt = "%s is $%d. You have $%d" % [one[0].to_upper() + one.substr(1), row.price, Save.money]
		return
	h.prompt = "E  Buy %s  $%d" % [one, row.price]
	if spice:
		h.prompt += ", a pinch makes a plate worth a heart more"
	elif short_of(boat.place).has(row.id):
		h.prompt += ", your kitchen is short of this"
	h.keys = "%d left    Hold E  More of them" % row.n if int(row.n) > 1 else "The last one"
	if _again(h, "good%d" % at):
		_exchange(boat.place, "take", "market", row.item, at)


## Any piece of the restaurant will do for the kitchen's receipts. The sign always stands.
## Where there's no restaurant yet, anything that's built will do.
func _exchange(id: int, action: String, lane: String, item: String, spot: int) -> void:
	var built := stock.cafe.world.base.pieces
	stock.cafe.hands._exchange(id if id != 0 or built.is_empty() else built.keys()[0], action, lane, item, spot)


## The same as on the sign, looked up twice a second at most.
func short_of(place: int) -> Dictionary:
	if Time.get_ticks_msec() > _short_at:
		_short_at = Time.get_ticks_msec() + 600
		_short = {}
		var s := stock.cafe.site(place)
		var rec: Dictionary = stock.cafe.places.get(place, {})
		if s != null and not StockNeeds.stores(s).is_empty():
			for row: Dictionary in StockNeeds.short(rec.get("menu", []), StockNeeds.stock(s)):
				_short[row.id] = true
	return _short


# ------------------------------------------------------------------ the wanted board

## What you have that answers a note: the thing to hand over, or "".
static func have_for(id: String) -> String:
	if id == Baking.ANY_FISH:
		var pick := Save._cheapest_fish(Save.bag, "any")
		return "catch:" + str(FishDB.get_species(int(Save.bag[pick].species)).id) if pick >= 0 else ""
	if id.begins_with("catch:"):
		return id if Save._cheapest_fish(Save.bag, str(Cookbook.fish_index(id))) >= 0 else ""
	if id == Honey.PLAIN:
		for one: String in Honey.kinds():
			if Save.count(one) > 0:
				return one
		return ""
	return id if Save.count(id) > 0 else ""


func board(h: Hands, p: Base.Piece) -> void:
	var id := stock.cafe.place_of(p)
	var rec: Dictionary = stock.cafe.places.get(id, {})
	if rec.is_empty():
		h.prompt = "Put it near your restaurant sign"
		return
	var list: Array = rec.get("wanted", [])
	var at := note_at(p, h._piece_hit.get("position", p.pos), list.size())
	var row: Dictionary = list[at] if at >= 0 else {}
	stock.view.point_note(p.id, at)
	# A thing in the paws can be pinned, whatever we look at.
	var held := h.player.held_item
	var one := StockNeeds.plain(held)
	if not held.is_empty() and StockBoard.pinnable(one) and Items.LIST.get(held, {}).get("dish", "") == "":
		var had := StockBoard.note(rec, one)
		h.keys = "LMB  Pin up %s" % StockData.name_of(one) if had.is_empty() else "LMB  Ask for one more"
		if Controls.tapped("reel"):
			stock.cafe.ask(id, "pin", {"item": held})
			h.player.swing()
			return
	if not row.is_empty():
		h.keys += ("    " if not h.keys.is_empty() else "") + "X  Take the note off"
		if Controls.tapped("take_down"):
			stock.cafe.ask(id, "unpin", {"item": row.id})
			return
	# Whatever you carry that's on the board, first of all what you look at.
	var give := have_for(row.id) if not row.is_empty() else ""
	if row.is_empty():
		for other: Dictionary in list:
			give = have_for(other.id)
			if not give.is_empty():
				row = other
				break
	if row.is_empty():
		h.prompt = "The kitchen has all it needs" if list.is_empty() else "Bring something that's on it, and the till pays you"
		if list.is_empty() and rec.menu.is_empty():
			h.prompt = "It fills up by itself once there's a menu"
		return
	var each := StockData.pay(row.id)
	if give.is_empty():
		var who: String = row.name if not String(row.by).is_empty() else "The kitchen"
		h.prompt = "%s needs %s, $%d%s from the till" % [who, StockData.count_words(row.id, row.n), each, " each" if int(row.n) > 1 else ""]
		return
	var words := StockData.count_words(StockNeeds.plain(give), 1)
	if int(rec.get("debt", {}).get(StockNeeds.plain(give), 0)) > 0 and not give.begins_with("catch:"):
		h.prompt = "E  Put %s back in the kitchen" % words
	elif row.by == Cafe.my_key():
		h.prompt = "E  Put %s in the icebox" % words
	else:
		h.prompt = "E  Bring %s  $%d" % [words, each]
	if int(row.n) > 1:
		h.prompt += ", %d still needed" % row.n
	if _again(h, "note" + str(row.id)):
		_exchange(p.id, "serve", "wanted", give, 0)
		h.player.swing()


## The note a look lands on, -1 for the bare cork.
static func note_at(p: Base.Piece, hit: Vector3, many: int) -> int:
	var at := p.node.to_local(hit)
	for i in mini(many, StockLooks.NOTES.size()):
		if absf(at.x - StockLooks.NOTES[i].x) < StockLooks.NOTE_SIZE.x * 0.56 and absf(at.y - StockLooks.NOTES[i].y) < StockLooks.NOTE_SIZE.y * 0.56:
			return i
	return -1


# ------------------------------------------------------------------ words on other things

## What keeps somebody who fishes here from fishing, or "".
func about(home: int) -> String:
	var c: Dictionary = stock.cafe.staff.crew.get(home, {})
	if c.get("job", "") != StockData.JOB:
		return ""
	var line: Dictionary = c.get("line", {})
	match String(line.get("trouble", "")):
		"spot": return "Can't find a place by the water"
		"pool": return "Wants a pool in the floor to fish from"
		"box": return "Wants an icebox for the fish"
		"full": return "The icebox is full"
	return ""


## ", 3 fish in the bucket" for a fisher who caught something, or "".
func bucket(home: int) -> String:
	var n: int = stock.cafe.staff.crew.get(home, {}).get("line", {}).get("bucket", []).size()
	return ", %d fish in the bucket" % n if n > 0 else ""


## One line about the kitchen on the sign, and one when a fisher is stuck.
func sign_line(id: int, rec: Dictionary, s: CafeSite) -> String:
	var out := StockNeeds.line(rec.menu, s)
	out = "The kitchen is short" + out.trim_prefix("Short") if out.begins_with("Short") else ""       # enough is no news
	for c: Dictionary in stock.cafe.staff.crew.values():
		var trouble: String = c.get("line", {}).get("trouble", "")
		if int(c.place) == id and c.job == StockData.JOB and not trouble.is_empty():
			out = "%s %s" % [CafePeople.name_of(c.who), {"spot": "can't find a place to fish", "pool": "needs a pool in the floor to fish", "box": "needs an icebox for the fish", "full": "can't get the fish in: the icebox is full"}[trouble]]
	return out
