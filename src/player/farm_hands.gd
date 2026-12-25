class_name FarmHands
## Fruit trees and the farm stand, from the player's side. The host checks every step.

const STOCK_EVERY := 0.2           # seconds between baskets while LMB is held


## A fruit tree: E shakes it. An axe takes out a young one; a grown tree only comes out
## with the hammer's X, so a stray swing never fells an orchard. The sapling comes back.
static func tree(hands: Hands, p: Base.Piece) -> bool:
	var player := hands.player
	hands.prompt = Orchard.words(p)
	var n := Orchard.fruit_on(p)
	if n > 0:
		hands.prompt += "    E  Shake"
		if Controls.tapped("interact"):
			var got := {Orchard.FRUIT[p.kind]: n + 1}            # room for a bee's extra one
			if not Save.room_for(got):
				hands._say("Your pack is full")
			else:
				player.world.base.ask(p.id, "shake")
				player.swing()
	if player.held == "axe" and Trees.stage(p) < 3:
		hands.prompt += "    HIT  Take out"
		hands._swing_at(p.id, Pieces.LIST[p.kind].cost, true)
	elif player.building():
		hands.prompt += "    X  Take out"
		return false
	return true


## The farm stand: LMB puts what you hold in a basket (hold to keep going), E takes
## your coins from the tin, or your goods back when there are no coins.
static func stand(hands: Hands, p: Base.Piece, go: bool) -> void:
	var player := hands.player
	var base := player.world.base
	var me := FarmStand.my_key()
	var coins := FarmStand.coins_for(p, me)
	var mine := FarmStand.goods_of(p, me)
	var item := player.held_item if player.held == "item" else ""
	var words := "empty baskets"
	if FarmStand.baskets_of(p).any(func(b: Dictionary) -> bool: return int(b.get("n", 0)) > 0):
		words = "a buyer may come " + GrowWords.when(maxf(0.0, float(p.data.next_sale) - Clock.now)) if p.data.has("next_sale") else ""
	var keys := PackedStringArray()
	if not item.is_empty() and FarmStand.sellable(item) and Save.count(item) > 0:
		if FarmStand.basket_for(p, item, me) >= 0:
			keys.append("LMB  Put out %s, $%d each" % [Items.name_of(item).to_lower(), FarmStand.price_of(item)])
			var ready := hands.garden.stand_ready(player)
			if (Controls.tapped("reel") or Controls.held("reel") and ready) and hands.garden.stand_free():
				hands.garden.stock(p, item)
		else:
			words = "the baskets are full"
	elif not item.is_empty() and not FarmStand.sellable(item):
		words = "for things you grew, gathered or cooked"
	if coins > 0:
		keys.append("E  Take $%d" % coins)
		if go:
			base.ask(p.id, "stand_take")
	elif not mine.is_empty():
		keys.append("E  Take your goods back")
		if go:
			if Save.room_for(mine):
				base.ask(p.id, "stand_take")
			else:
				hands._say("Your pack is full")
	hands.prompt = Pieces.LIST[p.kind].name + (", " + words if words else "")
	if not keys.is_empty():
		hands.prompt += "\n" + "    ".join(keys)
