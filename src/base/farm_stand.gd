class_name FarmStand
extends Node
## A little wooden stall by the garden. Players put produce in its baskets; now and
## then a neighbour or a visiting islander buys one thing, and the coins wait in a tin
## for whoever stocked it. The host keeps everything in the piece's data:
##   baskets  [{item, n, owner, name, price} or {}] x3
##   tin      {owner: coins}
##   next_sale  world time the next buyer may come, the same for every stand in the world
##   sale     [world time, basket, item, buyer] of the last sale. The buyer is "" when it was somebody
##            who is here anyway (StandBuyers), else the passer-by everybody sees drop in

const KIND := "farm_stand"
const BASKETS := 3
const ROOM := 8                              # of one thing in one basket
const SALE_EVERY := Vector2(0.033, 0.073)    # game days between buyers, by day
const MOST_AT_ONCE := 4                      # sales a long sleep can catch up on
const REACH := 3.6
## Produce without food that still sells.
const EXTRA := ["cocoa_beans", "coffee_beans", "beeswax", "sea_pearl"]
## Sold as seed at the shop for more than a crop of it is worth here.
const PRICES := {"cocoa_beans": 6, "coffee_beans": 5}
const PIECES := {
	"farm_stand": {"name": "Farm stand", "tab": "Garden", "slot": "free", "cost": {"plank": 6, "fibre": 6, "rope": 1}, "size": Vector3(1.9, 2.1, 1.1), "dry": true,
		"about": "Put produce in its baskets. Passers-by buy it, and the coins wait in the tin for you"},
}
const IDEAS := {
	"farm_stand": {"name": "Farm stand", "price": 60, "branch": "Garden", "card": Vector2i(3, 2), "pieces": ["farm_stand"]},
}

var base: Base
var buyers := StandBuyers.new(self)
var _next := NAN                             # when the next buyer comes, read from the stands after loading
var _open := false                           # something was out at the last look


static func fresh() -> Dictionary:
	var baskets: Array = []
	for i in BASKETS:
		baskets.append({})
	return {"baskets": baskets, "tin": {}}


## Anything grown, gathered, baked or cooked.
static func sellable(id: String) -> bool:
	var info: Dictionary = Items.LIST.get(id, {})
	if OwnPlants.is_item(id):
		return OwnPlants.learn(id)
	if not PrintWork.read_noodles(id).is_empty():
		return PrintLooks.learn(id)          # somebody calls it art
	if info.is_empty() or info.has("place") or info.has("ingredient") or info.has("pan_load") or id.begins_with("seed_") or id.begins_with("sapling_"):
		return false
	return float(info.get("food", 0)) > 0.0 or id in Items.FLOWERS or id in EXTRA or info.has("goods")


## What a buyer pays: the shop price plus a bit, or what it would be worth there.
static func price_of(id: String) -> int:
	if OwnPlants.is_item(id):
		return OwnPlants.price(id)
	if PRICES.has(id):
		return PRICES[id]
	var shop := int(Items.SEED_PRICES.get(id, 0))
	if shop > 0:
		return shop + maxi(1, shop / 10)
	var info: Dictionary = Items.LIST.get(id, {})
	if info.has("worth"):
		return int(info.worth) + 1        # honey kinds, the flower ones dearer
	if info.has("dish"):
		var meal := 12 + 6 * int(info.get("stars", 1))
		if info.get("whole", false):
			return meal * 4               # six slices, a little cheaper together
		if str(info.dish).begins_with("piece"):
			return meal / 2               # one cookie or bun of a tray of four
		return meal
	if id in Items.FLOWERS:
		return 4
	return maxi(3, roundi(2.0 + float(info.get("food", 2)) * 0.45))


## Who stocked something, without passing anyone's secret token around.
static func key_of(token: String) -> String:
	return token.sha256_text().left(16) if not token.is_empty() else ""


static func my_key() -> String:
	return key_of(Save.token.left(64).sha256_text())


static func baskets_of(p: Base.Piece) -> Array:
	var out: Array = p.data.get("baskets", [])
	while out.size() < BASKETS:
		out.append({})
	return out


## Where `item` from `owner` would go: a basket of the same with room, else an empty one.
static func basket_for(p: Base.Piece, item: String, owner: String) -> int:
	var baskets := baskets_of(p)
	for i in BASKETS:
		var b: Dictionary = baskets[i]
		if b.get("item", "") == item and b.get("owner", "") == owner and int(b.get("n", 0)) < ROOM:
			return i
	for i in BASKETS:
		if int(baskets[i].get("n", 0)) <= 0:
			return i
	return -1


static func goods_of(p: Base.Piece, owner: String) -> Dictionary:
	var out := {}
	for b: Dictionary in baskets_of(p):
		if b.get("owner", "") == owner and int(b.get("n", 0)) > 0:
			out[b.item] = int(out.get(b.item, 0)) + int(b.n)
	return out


static func coins_for(p: Base.Piece, owner: String) -> int:
	return int(p.data.get("tin", {}).get(owner, 0))


static func held(p: Base.Piece) -> int:
	var n := 0
	for b: Dictionary in baskets_of(p):
		n += int(b.get("n", 0))
	return n


# ------------------------------------------------------------------ the host

## A player puts one thing in, or takes their coins or goods. Answers through the
## paid-use receipt, so a refused item goes straight back to the pack.
func request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> void:
	var receipt: Variant = with.get("receipt", 0)
	var why := "It's gone" if p == null or p.kind != KIND else _request(peer, p, who, what, with)
	if receipt is int and int(receipt) > 0:
		base._use_answer.rpc_id(peer, receipt, why)
	elif not why.is_empty():
		base._refund.rpc_id(peer, {}, why)


func _request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> String:
	if who == null or who.asleep or who.frozen or not who.eye().is_finite():
		return "That won't work"
	if who.eye().distance_to(p.pos + Vector3.UP * 0.9) > REACH + (0.3 if not who.local else 0.0):
		return "Move closer"
	var frame := Engine.get_physics_frames()
	if frame < int(base.garden_last.get(peer, -100)) + 8:
		return "One thing at a time"
	base.garden_last[peer] = frame
	var owner := key_of(FishingContest.token(peer))
	if owner.is_empty():
		return "That won't work"
	var d := p.data
	d.merge(fresh())
	match what:
		"stand_stock":
			var item: Variant = with.get("item")
			if item is not String or not sellable(item):
				return "Only things you grew, gathered or cooked"
			var slot := basket_for(p, item, owner)
			if slot < 0:
				return "The baskets are full"
			var b: Dictionary = d.baskets[slot]
			if b.is_empty() or int(b.get("n", 0)) <= 0:
				b = {"item": item, "n": 0, "owner": owner, "name": Net.name_of(peer).left(16)}
				d.baskets[slot] = b
			b.price = price_of(item)
			b.n = int(b.n) + 1
		"stand_take":
			var coins := coins_for(p, owner)
			if coins > 0:
				d.tin.erase(owner)
				_coins.rpc_id(peer, coins)
			else:
				var goods := goods_of(p, owner)
				if goods.is_empty():
					return "Nothing of yours here"
				if who.local and not Save.room_for(goods):
					return "Your pack is full"
				for i in BASKETS:
					if d.baskets[i].get("owner", "") == owner:
						d.baskets[i] = {}
				_open = not _stands(true).is_empty()
				base._give.rpc_id(peer, goods)
		_:
			return "That won't work"
	base._tell(p)
	return ""


func _gap() -> float:
	var pulled := _stands(true).any(func(p: Base.Piece) -> bool: return base.own_plants.smells_good(p.pos))
	return randf_range(SALE_EVERY.x, SALE_EVERY.y) * Clock.DAY * (0.7 if pulled else 1.0)      # a smelly plant brings people over


## Another world.
func forget() -> void:
	buyers.forget()
	_next = NAN
	_open = false


## Nobody shops in the dark: then it's the next morning.
static func by_day(at: float) -> float:
	var part := fposmod(at / Clock.DAY, 1.0)
	if part >= Neighbours.DAWN and part < Neighbours.DUSK:
		return at
	return (floorf(at / Clock.DAY) + float(part >= Neighbours.DUSK) + Neighbours.DAWN + SALE_EVERY.x) * Clock.DAY


func _stands(stocked: bool) -> Array:
	return base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == KIND and (not stocked or held(p) > 0))


## The next buyer. After loading that's the soonest any stand was waiting for.
func _soonest() -> float:
	if is_nan(_next):
		for p: Base.Piece in _stands(true):
			if p.data.has("next_sale"):
				_next = minf(float(p.data.next_sale), _next) if not is_nan(_next) else float(p.data.next_sale)
		if is_nan(_next):
			_next = Clock.now + _gap()
	_next = by_day(minf(_next, Clock.now + SALE_EVERY.y * Clock.DAY))       # somebody may have changed the length of a day
	return _next


## Host, from the base's slow tick. One buyer at a time walks round all the stands in the
## world, so a second stand is more room and not more buyers. They only come by day, while somebody
## is in the world, and never take more than the baskets hold.
func tick(p: Base.Piece) -> bool:
	var d := p.data
	if not d.has("baskets") or held(p) <= 0:
		return false
	var now := Clock.now
	if base.world == null or base.world.players.is_empty():
		_open = false
		return false
	if not _open:
		_open = true
		_next = by_day(maxf(_soonest(), now + _gap() * 0.5))      # what's just been put out isn't gone in the same breath
	buyers.tick()
	if now < _soonest():
		if d.get("next_sale") == _next:
			return false
		d["next_sale"] = _next
		return true
	# Somebody on their way pays for all that came due meanwhile. After a sleep it's just sold.
	if buyers.out() or now - _next < SALE_EVERY.x * Clock.DAY and not base.world.weather.is_raining() and buyers.send(_stands(true)):
		return false
	_sell(now, null)
	return true


## Somebody from the island stands in front of this one.
func bought(p: Base.Piece) -> void:
	_sell(Clock.now, p)


## They turned round on the way.
func nobody_came() -> void:
	_next = by_day(maxf(_next, Clock.now + 12.0))


## All sales that are due, at this stand or at any.
func _sell(now: float, only: Base.Piece) -> void:
	var sold := {}
	var who := "" if only != null else _passer_by()
	for i in MOST_AT_ONCE:
		var open := _stands(true).filter(func(s: Base.Piece) -> bool: return only == null or s == only)
		if now < _next or open.is_empty():
			break
		var stand: Base.Piece = open.pick_random()
		sell_one(stand, now, who)
		base.own_plants.sold(str(stand.data.get("sale", [0, 0, ""])[2]))
		sold[stand] = true
		_next = by_day(_next + _gap())
	# A long sleep doesn't leave a queue of buyers waiting at the gate.
	if _next < now:
		_next = by_day(now + _gap())
	_open = not _stands(true).is_empty()
	for stand: Base.Piece in _stands(false):
		stand.data["next_sale"] = _next
		if sold.has(stand) or held(stand) > 0:
			base._tell(stand)


## Somebody who isn't on the island already.
func _passer_by() -> String:
	var here := base.world.print_shop._taken()
	var free := NeighbourPeople.PEOPLE.keys().filter(func(who: String) -> bool: return not here.has(who))
	return free.pick_random() if not free.is_empty() else ""


## One buyer takes one thing from a basket, and its price goes in the tin.
static func sell_one(p: Base.Piece, now: float, who := "") -> void:
	var d := p.data
	var full: Array[int] = []
	for i in BASKETS:
		if int(d.baskets[i].get("n", 0)) > 0:
			full.append(i)
	if full.is_empty():
		return
	var slot: int = full[randi() % full.size()]
	var b: Dictionary = d.baskets[slot]
	b.n = int(b.n) - 1
	var tin: Dictionary = d.get_or_add("tin", {})
	tin[b.owner] = int(tin.get(b.owner, 0)) + int(b.price)
	d["sale"] = [now, slot, b.item, who]
	if b.n <= 0:
		d.baskets[slot] = {}


@rpc("authority", "reliable", "call_local")
func _coins(amount: int) -> void:
	if amount <= 0 or amount > 100000:
		return
	Save.money += amount
	Save.touch()
	Sfx.play("coin", -4.0)
	base.said.emit("$%d from the farm stand" % amount)
