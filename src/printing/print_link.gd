class_name PrintLink
## The one place where the shop talks to the printers. Everything here reads or changes a printer's own data
## on the host; whoever calls it sends the piece round afterwards.
##
## STAND-IN: p.data.level (1 to 3), p.data.done {item, by}, p.data.loose (true). Connect the real printer here.


static func is_printer(p: Base.Piece) -> bool:
	return p != null and p.kind == PrintData.PRINTER


static func level(p: Base.Piece) -> int:
	return clampi(int(p.data.get("level", 1)), 1, 3)


## The print that is ready to be taken off: {item, by}, or {}. by: key of whoever started it.
static func finished_print(p: Base.Piece) -> Dictionary:
	var row: Variant = p.data.get("done")
	return row if row is Dictionary and PrintData.is_one(row.get("item")) else {}


## Takes it off. {item, by}, or {} when somebody was quicker.
static func take_print(p: Base.Piece) -> Dictionary:
	var row := finished_print(p).duplicate()
	p.data.erase("done")
	return row


static func is_loose(p: Base.Piece) -> bool:
	return p.data.get("loose", false) == true


static func save_loose(p: Base.Piece) -> void:
	p.data.erase("loose")


# ------------------------------------------------------------------ all of them

static func printers(world: World) -> Array:
	world.neighbours.rooms.index()
	return world.neighbours.rooms.kinds.get(PrintData.PRINTER, [])


## The best printer in the world, 0 for none.
static func best(world: World) -> int:
	var most := 0
	for p: Base.Piece in printers(world):
		most = maxi(most, level(p))
	return most
