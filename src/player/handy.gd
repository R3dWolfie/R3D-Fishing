class_name Handy
extends RefCounted
## The middle mouse button: whatever you look at, you have in your paw what goes with it.

const FAR := 8.0


static func pick(p: Player) -> void:
	var world := p.world
	var seen := p.hands.aimed_piece(FAR)
	if seen != null:
		_piece(p, seen)
		return
	var i := world.harvest.aimed(p.eye(), p.look_basis() * Vector3.FORWARD)
	if i < 0:
		return
	var tool: String = Harvest.KINDS[world.harvest.kinds[i]].tool
	if tool:
		_tool(p, tool)
	else:
		p.hold_item(Harvest.KINDS[world.harvest.kinds[i]].gives.keys()[0])


static func _tool(p: Player, tool: String) -> void:
	if not p.hold(tool):
		p.angler.message.emit("You need %s" % ("an axe" if tool == "axe" else "a pickaxe"))


static func _piece(p: Player, seen: Base.Piece) -> void:
	if Trees.SECONDS.has(seen.kind):
		_tool(p, "axe")
	elif not PieceItems.fits(seen.kind):
		var item: String = str(Pieces.LIST[seen.kind].cost.keys()[0]) if not Pieces.LIST[seen.kind].cost.is_empty() else ""
		if item.is_empty() or not p.hold_item(item):
			p.angler.message.emit("You have no more of these")
	elif PieceItems.count(seen.kind) > 0 or PieceItems.locked(p.world, seen.kind).is_empty() and (Rules.on("free_building") or not p.world.base.split_cost(PieceItems.worth(seen.kind), p.global_position).is_empty()):
		if Controls.block():
			p.hold_item(PieceItems.id(seen.kind))
		elif Save.tool_for("hammer"):
			p.hands.builder.choose(seen.kind)
	else:
		p.angler.message.emit("You have no more of these")
