class_name PieceItems
## Every piece you can build is also a thing in the pack: "piece:wall" is a wall, made in the
## pack, held in the hand and put down with a click. Taken down it's a wall in the pack again.
##
## Such a thing is worth exactly what the piece costs, no more and no less, and only the
## player's own side knows about it. When one is put down its materials are paid like always,
## so the host, the prices and the other players have nothing new to learn, and nothing can be
## lost or doubled on the way. With none left in the pack a click pays with materials straight
## away: that's how the hammer of the classic keys works, and how a wall stays in the hand as
## long as there are planks.

const ITEM := "piece:"
const WAIT := 4000               # ms a taken down piece may take to come back

static var _coming: Array = []   # [kind, until]: taken down, the host will send its materials
static var _sent: Array = []     # the same for one we put down, in case the host says no
static var _busy := false


static func id(kind: String) -> String:
	return ITEM + kind


static func is_one(item: String) -> bool:
	return item.begins_with(ITEM) and Pieces.LIST.has(item.trim_prefix(ITEM))


static func kind_of(item: String) -> String:
	return item.trim_prefix(ITEM)


## Whether this piece can be a thing in the pack at all. Chairs, signs and the like, which come
## out of a machine, have been things of their own all along.
static func fits(kind: String) -> bool:
	var info: Dictionary = Pieces.LIST.get(kind, {})
	return info.has("tab") or kind in Pieces.OLD


## Looks that share an entry are one thing in the pack: the straw umbrella comes back as an umbrella.
static func one_of(kind: String) -> String:
	for first: String in DeckData.FAMILIES:
		if kind in DeckData.FAMILIES[first]:
			return first
	return kind


## After the lists have changed: every piece as an item. Called when mods are read.
static func install() -> void:
	for kind: String in Pieces.LIST:
		if fits(kind) and not Items.LIST.has(ITEM + kind):
			var one := {"name": Pieces.LIST[kind].name, "place": kind, "piece": true}
			if Pieces.LIST[kind].has("about"):
				one["about"] = Pieces.LIST[kind].about
			Items.LIST[ITEM + kind] = one


## What one is worth. Deeper rooms need more on the spot, that's paid on the spot.
static func worth(kind: String, times := 1) -> Dictionary:
	var out := Pieces.cost_of(kind, 0)
	for item: String in out:
		out[item] = int(out[item]) * times
	return out


static func count(kind: String) -> int:
	return Save.count(ITEM + kind)


static func _swap(take: Dictionary, give: Dictionary) -> void:
	for item: String in take:
		var left := int(Save.pack.get(item, 0)) - int(take[item])
		if left > 0:
			Save.pack[item] = left
		else:
			Save.pack.erase(item)
	for item: String in give:
		Save.pack[item] = int(Save.pack.get(item, 0)) + int(give[item])


## Puts one down. `act` is the usual way to build it, which pays with materials: the ones this
## piece is made of. Anything it didn't pay goes back into the piece.
static func pay_with(kind: String, act: Callable) -> String:
	if _busy or count(kind) <= 0 or Rules.on("free_building"):
		return act.call()
	_busy = true
	var cost := worth(kind)
	var before := Save.pack.duplicate()
	_swap({ITEM + kind: 1}, cost)
	var back: Array = [kind, Time.get_ticks_msec() + WAIT]          # a click may also take a cable down
	if Controls.block():
		_coming.append(back)
	var why: String = act.call()
	var paid: bool = cost.is_empty() or cost.keys().any(func(item: String) -> bool: return int(Save.pack.get(item, 0)) < int(before.get(item, 0)) + int(cost[item]))
	_busy = false
	if not why.is_empty() or not paid:
		_swap(cost, {ITEM + kind: 1})
		if not why.is_empty():
			_coming.erase(back)
	else:
		_coming.erase(back)
		_sent.append([kind, Time.get_ticks_msec() + WAIT])
	Save.touch()
	return why


## We just asked for this one to come down. `items` is what it gives back, where that's known: a
## small rug isn't worth a whole one, so nothing is waited for.
static func await_back(kind: String, items := {}) -> void:
	kind = one_of(kind)
	if Controls.block() and fits(kind) and (items.is_empty() or preview(kind, items).has(ITEM + kind)):
		_coming.append([kind, Time.get_ticks_msec() + WAIT])


## What it will be, to see whether there's room for it.
static func preview(kind: String, items: Dictionary) -> Dictionary:
	kind = one_of(kind)
	return _turned(items, [[kind, Time.get_ticks_msec() + WAIT]]) if Controls.block() and fits(kind) else items


## What the host sends after something was taken down, with the piece in place of its materials.
static func came(items: Dictionary) -> Dictionary:
	return _turned(items, _coming)


## The same for what comes back because somebody else was faster, or the spot was taken.
static func refused(items: Dictionary) -> Dictionary:
	# The last one first: those before it are most likely standing.
	_sent.reverse()
	var out := _turned(items, _sent)
	_sent.reverse()
	return out


static func _turned(items: Dictionary, waiting: Array) -> Dictionary:
	var now := Time.get_ticks_msec()
	for row: Array in waiting.duplicate():
		if int(row[1]) < now:
			waiting.erase(row)
	for row: Array in waiting:
		var cost := worth(row[0])
		if cost.is_empty() or not cost.keys().all(func(item: String) -> bool: return Honey.count(item, func(k: String) -> int: return int(items.get(k, 0))) >= int(cost[item])):
			continue
		var out := items.duplicate()
		for item: String in Honey.settle(cost, func(k: String) -> int: return int(items.get(k, 0))):
			out[item] = int(out[item]) - int(Honey.settle(cost, func(k: String) -> int: return int(items.get(k, 0)))[item])
			if out[item] <= 0:
				out.erase(item)
		out[ITEM + row[0]] = int(out.get(ITEM + row[0], 0)) + 1
		waiting.erase(row)
		return out
	return items


# ------------------------------------------------------------------ in the pack

## Why this can't be made yet, "" when it can. Materials are another matter.
static func locked(world: World, kind: String) -> String:
	var idea := Ideas.for_piece(kind)
	if not Ideas.has(idea):
		return Ideas.price_text(idea)
	if not world.isles.knows_plan(kind):
		return "Find its plan in a buried chest" if not world.finds.knows_plan(kind) else world.isles.need_plan(kind)
	return world.cafe.need_shells(kind)


## How many could be made from the pack and the chests around.
static func possible(world: World, kind: String, stock: Dictionary) -> int:
	var most := 99
	for item: String in worth(kind):
		var have := Honey.count(item, Save.count) + Honey.count(item, func(k: String) -> int: return int(stock.get(k, 0)))
		most = mini(most, floori(have / float(worth(kind)[item])))
	return most


static func make(world: World, kind: String, times := 1) -> String:
	var why := locked(world, kind)
	if why:
		return why
	var pay: Array = world.base.split_cost(worth(kind, times), world.me.global_position)
	if pay.is_empty():
		return "Not enough materials"
	var gives := {ITEM + kind: times}
	var after := Save.pack.duplicate()
	for item: String in pay[0]:
		after[item] = int(after.get(item, 0)) - int(pay[0][item])
		if after[item] <= 0:
			after.erase(item)
	after[ITEM + kind] = int(after.get(ITEM + kind, 0)) + times
	if Save.slots_used(after) > Save.slots():
		return "Your pack is full"
	Save.take(pay[0])
	if pay[1].is_empty():
		world.base.gave.emit(gives)
	else:
		world.base._request_craft.rpc_id(1, gives, pay[0], pay[1])
	return ""


## Back into what it's made of, all of it.
static func apart(kind: String, times := 1) -> String:
	times = mini(times, count(kind))
	if times <= 0:
		return "You have none of these"
	var back := worth(kind, times)
	var after := Save.pack.duplicate()
	after[ITEM + kind] = int(after[ITEM + kind]) - times
	if after[ITEM + kind] <= 0:
		after.erase(ITEM + kind)
	for item: String in back:
		after[item] = int(after.get(item, 0)) + int(back[item])
	if Save.slots_used(after) > Save.slots():
		return "Your pack is full"
	Save.take({ITEM + kind: times})
	Save.give(back)
	return ""


## The line over the hotbar while one is in the hand. How many are left stands on the hotbar;
## with none left it says what another one takes.
static func left_words(world: World, kind: String, stock: Dictionary) -> String:
	var name_: String = Pieces.LIST[kind].name
	if Rules.on("free_building") or count(kind) > 0:
		return ""
	var parts := PackedStringArray()
	for item: String in worth(kind):
		parts.append("%d/%d %s" % [Save.count(item) + int(stock.get(item, 0)), worth(kind)[item], Items.name_of(item).to_lower()])
	return "%s    %s" % [name_, ", ".join(parts)]


## The last one is down: it leaves the hand, unless there's material for another.
static func used_up(p: Player, kind: String) -> void:
	if Save.hotbar[Save.hot] != ITEM + kind or count(kind) > 0 or Rules.on("free_building") and not kind in Pieces.ONCE:
		return
	if kind in Pieces.ONCE or p.world.base.split_cost(worth(kind), p.global_position).is_empty():
		Save.hotbar[Save.hot] = ""
		Save.touch()
