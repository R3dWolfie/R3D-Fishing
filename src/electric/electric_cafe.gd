class_name ElectricCafe
extends RefCounted
## What the electric kitchen brings a restaurant: guests who'd like a drink beside their dish, and
## a little extra for what lies on a waffle. Nobody minds when there's no drink.

const NOON := 0.34                 # share of the day
const ASKS := 0.70                 # how many guests would like one
const MORNING := 0.16              # and so many more before noon
const PULL := 1.45                 # how much sooner a waffle is ordered before noon
const TOP_PAYS := 3                # for each thing on a waffle
const KINDS := {"coffee": 1.0, "milk": 0.8, "iced": 0.55}


static func morning() -> bool:
	return Clock.part() < NOON


## The coffee machine of this place that could make one now, null for none.
static func machine(cafe: Cafe, s: CafeSite) -> Base.Piece:
	if s == null:
		return null
	for p: Base.Piece in s.gear:
		if p.kind == ElectricData.COFFEE and Electric.ready(cafe.world.base.power, p) and _beans(cafe, p):
			return p
	return null


static func _beans(cafe: Cafe, p: Base.Piece) -> bool:
	return int(Electric.coffee(p).get("beans", 0)) > 0 or int(cafe.world.base.stock_near(p.pos).get(ElectricData.BEANS, 0)) > 0


## Host: they have just ordered. Would they like something to drink with it?
static func order(cafe: Cafe, v: Dictionary, s: CafeSite, rng: RandomNumberGenerator) -> void:
	v.erase("drink")
	if v.has("party") or v.has("cup") or rng.randf() > ASKS + (MORNING if morning() else 0.0):
		return
	var p := machine(cafe, s)
	if p != null:
		v.drink = kind_for(cafe, p, rng)


## What somebody would like out of this machine, with what there is for it.
static func kind_for(cafe: Cafe, p: Base.Piece, rng: RandomNumberGenerator) -> String:
	var able := {"coffee": KINDS.coffee}
	if int(Electric.coffee(p).get("milk", 0)) > 0 or int(cafe.world.base.stock_near(p.pos).get(ElectricData.MILK, 0)) > 0:
		able.milk = KINDS.milk
	if Electric.ice_near(cafe.world.base, p):
		able.iced = KINDS.iced * (2.0 if Seasons.now() == Seasons.SUMMER else 1.0)
	var sum := 0.0
	for kind: String in able:
		sum += able[kind]
	var pick := rng.randf() * sum
	for kind: String in able:
		pick -= able[kind]
		if pick <= 0.0:
			return kind
	return "coffee"


static func wants(v: Dictionary) -> bool:
	return v.has("drink") and not v.has("cup") and v.phase in ["waiting", "eating", "thirsty"]


## " and a coffee", for the line that says what they'd like.
static func beside(v: Dictionary) -> String:
	return " and " + Drinks.one(v.drink) if wants(v) else ""


static func pull(dish: String) -> float:
	return PULL if dish == ElectricFood.WAFFLE and morning() else 1.0


## Host: a cup set down in front of them. It goes on the bill, or waits for one.
static func serve(cafe: Cafe, v: Dictionary, item: String, own_paws: bool, server := "") -> void:
	# A cup from you is worth all of it. From somebody on the staff the picture is only to look at.
	var pay := Drinks.price(item if own_paws else Drinks.plain(Drinks.kind_of(item), int(Items.LIST[item].stars)))
	v.cup = item
	if not own_paws:
		v.cup_hearts = 0.15 * float(Drinks.kind_of(item) == v.get("drink", ""))
	else:
		v.cup_hearts = 0.25 * float(int(Items.LIST[item].stars) == 3) + 0.15 * float(Drinks.kind_of(item) == v.get("drink", "")) + 0.25 * float(not Drinks.art_of(item).is_empty()) + 0.1
	if v.has("bill"):
		v.bill.pay = int(v.bill.pay) + pay
	else:
		v.drink_due = pay
	if v.has("bar"):
		CoffeeBar.served(cafe, v, server)     # that's what they came for
	cafe.guests.publish(v)


static func by_hand(cafe: Cafe, v: Dictionary, item: String, peer := 0) -> String:
	if not Drinks.is_cup(item):
		return "That's no cup"
	if v.is_empty() or not wants(v):
		return "They don't want a drink"
	serve(cafe, v, item, true, Cafe.key_of(peer) if peer > 0 else "")
	return ""


## The dish has come: the drink they had before it, and what lies on their waffle.
static func on_bill(v: Dictionary, pay: int, item: String) -> int:
	pay += int(v.get("drink_due", 0)) + TOP_PAYS * ElectricFood.tops_of(item).size()
	v.erase("drink_due")
	return pay


## Beans and coconuts the kitchen is short of, for whoever fetches from a storage chest.
static func short(s: CafeSite, have: Dictionary) -> Dictionary:
	if not s.gear.any(func(p: Base.Piece) -> bool: return p.kind == ElectricData.COFFEE):
		return {}
	var out := {}
	for row: Array in [[ElectricData.BEANS, ElectricData.HOPPER], [ElectricData.MILK, 2]]:
		if int(have.get(row[0], 0)) < int(row[1]) / 2:
			out[row[0]] = row[1]
	return out


static func hearts(v: Dictionary) -> float:
	return float(v.get("cup_hearts", 0.0)) + 0.3 * ElectricFood.tops_of(v.get("plate", "")).size() + (0.3 if v.get("dish", "") == ElectricFood.WAFFLE and morning() else 0.0)


## They had their drink and go without a dish: it still counts.
static func leaves(cafe: Cafe, v: Dictionary) -> void:
	if v.has("drink_due") and cafe.places.has(v.place):
		cafe._settle_into(cafe.places[v.place], {"pay": v.drink_due, "tip": 0, "by": "", "server": "", "gift": ""})
		cafe.tell(v.place)
	v.erase("drink_due")


## A cup in the paws, and somebody who'd like one. True when that used the click.
static func hands(cafe: Cafe, h: Hands, v: Dictionary) -> bool:
	if not wants(v) or not Drinks.is_cup(h.player.held_item):
		return false
	h.prompt = "LMB  Give %s the %s" % [CafePeople.name_of(v.who), Items.name_of(h.player.held_item).to_lower()]
	h.keys = ""
	if Controls.tapped("reel"):
		cafe.hands._exchange(v.place, "serve", "guest", h.player.held_item, v.id)
		h.player.swing()
	return true
