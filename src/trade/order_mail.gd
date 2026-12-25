class_name OrderMail
extends RefCounted
## Orders as letters in the book. The list of orders is the same for everybody, and whoever belongs to the
## company writes the letters into their own book from it: once when somebody asks, once when they thank.

const MARK := "order:"
const USUAL := {"jam": "cherry", "candle": "beeswax", "pickles": "carrot"}      # for "about $50"


## "order:<world>:<id>:ask" or ":thanks".
static func letter_key(world: World, id: int, thanks: bool) -> String:
	return "%s%s:%d:%s" % [MARK, str(world.isles.world_id).left(12), id, "thanks" if thanks else "ask"]


## Looks through the list and puts what's new into the book.
static func sort(trade: Trade) -> void:
	if Net.dedicated or trade.world.me == null:
		return
	var mine := Companies.mine()
	if mine.is_empty():
		return
	for r: Dictionary in trade.orders.list:
		if r.company != mine:
			continue
		var spec := OrderLetters.spec(r.kind)
		if r.state == "asked" and not has(letter_key(trade.world, r.id, false)):
			_keep(trade, letter_key(trade.world, r.id, false), r, str(spec.ask), [])
		elif r.state == "done" and int(r.by.get(FarmStand.my_key(), [0, 0])[0]) > 0 and not has(letter_key(trade.world, r.id, true)):
			OrderPicture.thank(trade, r.duplicate(true))


static func has(key: String) -> bool:
	return Post.mine().any(func(row: Dictionary) -> bool: return row.key == key)


static func _keep(trade: Trade, key: String, r: Dictionary, text: String, pics: Array, words := []) -> void:
	if has(key):
		return
	Post.keep({"key": key, "from": OrderLetters.name_of(r.kind), "text": Post.clean(text), "day": Clock.day(), "words": words, "read": false}, pics)
	trade.world.post.arrived.emit()
	trade.world.together.told.emit("A letter from %s" % OrderLetters.name_of(r.kind))


## The order a letter in the book is about, {} for any other letter.
static func order_of(world: World, key: String) -> Dictionary:
	if not key.begins_with(MARK) or not key.ends_with(":ask") or key.get_slice(":", 1) != str(world.isles.world_id).left(12):
		return {}
	return world.trade.orders.order(key.get_slice(":", 2).to_int())


## The letter that asks something of our company right now, "" when there's none.
static func waiting(trade: Trade) -> Dictionary:
	for r: Dictionary in trade.orders.of(Companies.mine(), ["asked"]):
		return r
	return {}


## The letter that lies on the sign's table: one that nobody has read yet, or one that wants an answer.
## [its key, who it's from], or [].
static func next(trade: Trade) -> Array:
	var here := MARK + str(trade.world.isles.world_id).left(12)
	for row: Dictionary in Post.mine():
		if not row.read and String(row.key).begins_with(here) and String(row.key).ends_with("thanks"):
			return [row.key, row.from]
	var r := waiting(trade)
	return [letter_key(trade.world, r.id, false), OrderLetters.name_of(r.kind)] if not r.is_empty() else []


## Under a letter: yes or not now, or how far the crate is.
static func buttons(p: Panels, key: String, list: Array) -> void:
	var r := order_of(p.world, key)
	if r.is_empty() or r.state != "asked":
		return
	var say := func(yes: bool) -> void:
		p.world.trade.base.ask(0, "trade_answer", {"order": r.id, "yes": yes})
		Sfx.play("needle", -10.0, 1.1 if yes else 0.8)
		if yes:
			p.world.trade.base.said.emit("Your crate stands on the pier")
		p.close()
	list.append(["We'll do it", say.bind(true), Color("cf6f5a")])
	list.append(["Not now", say.bind(false), Color("8a6a5c")])


## The last line of a letter, small: what it's about, in plain words.
static func line(world: World, key: String) -> String:
	var r := order_of(world, key)
	if r.is_empty():
		return ""
	var spec := OrderLetters.spec(r.kind)
	var words := OrderLetters.wants(r.kind, r.raw)
	if r.state == "asked":
		return "%s, for about $%d%s" % [words.left(1).to_upper() + words.substr(1), about(r), ", in %d days if you can" % int(spec.days) if int(spec.get("days", 0)) > 0 else ""]
	return "%d of %d are in the crate" % [Orders.filled(r), r.n] if r.state == "open" else "It's on its way"


static func about(r: Dictionary) -> int:
	var spec := OrderLetters.spec(r.kind)
	return roundi((Goods.price(spec.good, USUAL[spec.good], 3) * int(r.n) + int(spec.bonus)) / 5.0) * 5
