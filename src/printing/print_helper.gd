class_name PrintHelper
extends RefCounted
## Somebody who works at the counter. Hired, paid and sent to bed like people who gather for a chest (src/hired);
## what they do is here. They take finished prints to the shelf or into the box of a big order, hold a loose one
## down, and stand behind the counter. Starting a print and its first layer they leave to you.
##
## Steps: "" (what next?), to_loose, save, to_print, take, to_shelf, put, idle

const AROUND := 16.0                # from the counter to a printer
const SAVE := 2.4
const TAKE := 1.3
const PUT := 0.9
const YES := ["All right. Where's the shelf? Ah.", "Yes. I won't touch the nozzle.", "I can do that. Prints go here?"]
const SAVED := ["I've got it. It was sliding off.", "Hold still. There.", "That one nearly went for a walk."]
const FULL := ["The shelf's full. I'll hold this one.", "No room on the shelf."]

var shop: PrintShop


func on_duty(p: Base.Piece) -> bool:
	return shop.world.hired.crew.values().any(func(c: Dictionary) -> bool: return int(c.chest) == p.id)


## Do they stand at the counter, with their paws free to hand something over?
func at_counter(p: Base.Piece) -> bool:
	return shop.world.hired.crew.values().any(func(c: Dictionary) -> bool: return int(c.chest) == p.id and c.step == "idle")


## One look at the work, four times a second. c: a row of Hired.crew, row: p.data.hired
func work(c: Dictionary, p: Base.Piece, row: Dictionary) -> void:
	var hired := shop.world.hired
	var goal: Base.Piece = shop.world.base.pieces.get(c.get("printer", 0))
	match String(c.step):
		"":
			_decide(c, p, row)
		"to_loose":
			if goal == null or not PrintLink.is_loose(goal):
				hired._next(c, "")
			elif hired._there(c):
				_stand(c, goal.pos, NeighbourPose.WORK)
				hired._next(c, "save")
		"save":
			if c.t > SAVE:
				if goal != null and PrintLink.is_loose(goal):
					PrintLink.save_loose(goal)
					shop.world.base._tell(goal)
					hired._says(c.home, PrintShopData.pick(SAVED, int(Clock.now)))
				_stand(c, p.pos, NeighbourPose.WAIT)
				hired._next(c, "")
		"to_print":
			if goal == null or PrintLink.finished_print(goal).is_empty():
				hired._next(c, "")
			elif hired._there(c):
				hired._next(c, "take")
		"take":
			if c.t > TAKE:
				var got := PrintLink.take_print(goal) if goal != null else {}
				if not got.is_empty():
					PrintLooks.learn(got.item)
					row["print"] = {"item": got.item, "by": str(got.get("by", ""))}
					shop.world.base._tell(goal)
					shop.world.base._tell(p)
				hired._next(c, "")
		"to_shelf":
			if hired._there(c):
				hired._next(c, "put")
		"put":
			if c.t > PUT:
				_put(c, p, row)
		"idle":
			if c.t > 1.0:
				hired._next(c, "")


func _decide(c: Dictionary, p: Base.Piece, row: Dictionary) -> void:
	var hired := shop.world.hired
	if c.t < 0.3:
		return
	if int(row.worked) != Clock.day():
		hired._end(c.home)
		return
	var holds: bool = row.has("print")
	if hired._late() and (not holds or PrintShopData.free_place(p) < 0):
		hired._says(c.home, HiredData.TIRED[posmod(int(c.home) + Clock.day(), HiredData.TIRED.size())])
		row["done"] = Clock.day()
		hired._end(c.home)
		return
	if not holds:
		for loose: Base.Piece in _near(p, func(o: Base.Piece) -> bool: return PrintLink.is_loose(o)):
			if _walk(c, loose, "to_loose"):
				c["printer"] = loose.id
				return
		if PrintShopData.free_place(p) >= 0 or not PrintShopData.big(p).is_empty():
			for ready: Base.Piece in _near(p, func(o: Base.Piece) -> bool: return not PrintLink.finished_print(o).is_empty() and _takes(p, PrintLink.finished_print(o).item)):
				if _walk(c, ready, "to_print"):
					c["printer"] = ready.id
					return
	var spot := behind(p)
	var at := hired._at(c)
	if spot.is_finite() and at.distance_to(spot) > 0.25:
		var trail := shop.world.neighbours.walk.route(at, spot)
		if not trail.is_empty():
			hired._go(c, trail, NeighbourPose.WAIT, p.pos - spot)
			hired._next(c, "to_shelf")
			return
	hired._next(c, "put" if holds else "idle")


## Room for it, on the shelf or in the box?
func _takes(p: Base.Piece, item: String) -> bool:
	return PrintShopData.free_place(p) >= 0 or not PrintShopData.big_full(p) and PrintShopData.fits(item, PrintShopData.big(p))


func _put(c: Dictionary, p: Base.Piece, row: Dictionary) -> void:
	var hired := shop.world.hired
	if not row.has("print"):
		hired._next(c, "")
		return
	var it: Dictionary = row.print
	# Somebody's wish first, then the box.
	var asked := PrintShopData.slips(p).any(func(s: Dictionary) -> bool: return PrintShopData.fits(it.item, s) and PrintShopData.find(p, s) < 0)
	var boxed: bool = not asked and shop.into_box(p, it.item, it.by).is_empty()
	if boxed or shop.put(p, it.item, it.by).is_empty():
		row.erase("print")
		row.erase("full")
		shop.world.base._tell(p)
	else:
		if not row.has("full"):
			row["full"] = true
			hired._says(c.home, PrintShopData.pick(FULL, int(c.home)))
		c.rest = 5.0
	hired._next(c, "")


## Behind the counter, between the shelf and the box.
func behind(p: Base.Piece) -> Vector3:
	var s := shop._shop(p)
	for along: float in [-0.35, 0.1, -0.8, 0.6]:
		var at: Vector3 = s.site.before(p, 0.86, along)
		if at.is_finite():
			return at
	return Vector3.INF


func _near(p: Base.Piece, which: Callable) -> Array:
	var out := PrintLink.printers(shop.world).filter(func(o: Base.Piece) -> bool: return o.pos.distance_to(p.pos) < AROUND and which.call(o))
	out.sort_custom(func(a: Base.Piece, b: Base.Piece) -> bool: return a.pos.distance_squared_to(p.pos) < b.pos.distance_squared_to(p.pos))
	return out


func _walk(c: Dictionary, to: Base.Piece, step: String) -> bool:
	var hired := shop.world.hired
	var trail := hired._site(to).way_to(to, hired._at(c))
	if trail.is_empty():
		return false
	hired._go(c, trail, NeighbourPose.WAIT, to.pos - trail.points[-1])
	hired._next(c, step)
	return true


func _stand(c: Dictionary, look: Vector3, job: String) -> void:
	var at := shop.world.hired._at(c)
	shop.world.hired._plan(c, NeighbourPose.still(at, job, 0, look - at))


## They stop working here: what they carried goes on the shelf, or to whoever let them go.
func let_go(p: Base.Piece, peer: int) -> void:
	var row: Dictionary = p.data.get("hired", {})
	if not row.has("print"):
		return
	if not shop.put(p, row.print.item, row.print.by).is_empty():
		shop.world.base._give.rpc_id(peer, {row.print.item: 1})
	row.erase("print")
