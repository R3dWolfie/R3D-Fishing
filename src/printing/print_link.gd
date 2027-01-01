class_name PrintLink
## The one place where the shop talks to the printers. Everything here reads or changes a printer's own data
## on the host; whoever calls it sends the piece round afterwards.


static func is_printer(p: Base.Piece) -> bool:
	return p != null and p.kind == PrintData.PRINTER


static func level(p: Base.Piece) -> int:
	return PrintWork.level(p)


## The print that is ready to be taken off: {item, by}, or {}. by: key of whoever started it.
static func finished_print(p: Base.Piece) -> Dictionary:
	if BrassData.is_bench(p):                  # something made by hand at the lathe or the router: src/brass
		return {"item": BrassWork.item_of(p), "by": BrassWork.job(p).get("by", "")} if BrassWork.step(p) == "done" else {}
	return {"item": PrintWork.item_of(p), "by": PrintWork.job(p).get("by", "")} if PrintWork.step(p) == "done" else {}


## Takes it off. {item, by}, or {} when somebody was quicker.
static func take_print(p: Base.Piece) -> Dictionary:
	var row := finished_print(p)
	if not row.is_empty():
		p.data.erase("made" if BrassData.is_bench(p) else "job")
	return row


static func is_loose(p: Base.Piece) -> bool:
	return PrintWork.step(p) == "loose"


static func save_loose(p: Base.Piece) -> void:
	PrintWork.settle(p)


# ------------------------------------------------------------------ all of them

static func printers(world: World) -> Array:
	world.neighbours.rooms.index()
	return world.neighbours.rooms.kinds.get(PrintData.PRINTER, [])


## Everything something finished can be taken off: the printers, and the lathe and the router with their idea.
static func makers(world: World) -> Array:
	var out := printers(world).duplicate()
	if Ideas.has(BrassData.IDEA):
		for kind: String in BrassData.BENCHES:
			out.append_array(world.neighbours.rooms.kinds.get(kind, []))
	return out


## Is there anything people could ask for?
static func makes(world: World) -> bool:
	return best(world) > 0 or not BrassData.able(world).is_empty()


## The best printer in the world, 0 for none.
static func best(world: World) -> int:
	var most := 0
	for p: Base.Piece in printers(world):
		most = maxi(most, level(p))
	return most
