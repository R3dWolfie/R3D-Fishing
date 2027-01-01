class_name WallSnap
## Aim at a wall, or at the floor close to one, and furniture stands with its back to it,
## flush and square. R turns it a quarter at a time from there. Small things, rugs and
## pieces that belong in the open keep the old free placement.

const NEAR := 0.9                  # how close to a wall the look has to land
const GAP := 0.16                  # from the wall's middle line to the furniture's back
const OPEN_AIR := ["campfire", "hot_tub", "frog_pond", "stepping_stones", "trap", "castle", "stool", "dinner_table", "cafe_loft", "balcony_table",
	"flower_bed", "scarecrow", "turbine", "sail_wheel", "sunflower_panel", "tide_wheel", "wire_post", "sprinkler",
	"tree_palm", "tree_pine", "parasol", "bird_house", "garden_light", "wind_chime", "string_lights", "bunting", "windup_crab", "line_post"] + LivelyData.RAILS + [FieldData.ROW, FieldData.SHED]


static func fits(kind: String) -> bool:
	var info: Dictionary = Pieces.LIST.get(kind, {})
	return info.get("slot", "") == "free" and info.has("size") and not info.get("small", false) \
		and not info.get("flat", false) and not info.get("wet", false) and not RoomFurniture.mounted(kind) \
		and kind not in OPEN_AIR and (info.get("tab", "") != DeckData.TAB or kind in ["net_rack", "crate_stack", "pot_group", "deck_bed"]) and not Trees.SECONDS.has(kind) and not RacePieces.LIBRARY.has(kind) \
		and not kind.begins_with(NeighbourPeople.PORTRAIT) and kind != NeighbourPeople.MAT


## [position, yaw] against the nearest wall of the cell, or [] when none is near.
static func site(base: Base, kind: String, at: Vector3, floor_y: float, turns: int) -> Array:
	var c := Pieces.cell_of(Vector3(at.x, floor_y + 0.2, at.z))
	var middle := Pieces.center(c)
	var best := -1
	var nearest := NEAR
	for d in 4:
		var wall := base.piece_in(Base.edge_key(c, d))
		if wall == null or not (Pieces.role(wall.kind) in ["wall", "window"] or wall.kind == "half_wall"):
			continue
		var gap := Pieces.CELL * 0.5 - (at - middle).dot(Vector3(Pieces.DIRS[d]))
		if gap < nearest:
			nearest = gap
			best = d
	if best < 0:
		return ReefRooms.against(base, kind, at, floor_y, turns)
	var out := Vector3(Pieces.DIRS[best])
	var along := Vector3(-out.z, 0, out.x)
	var size: Vector3 = Pieces.LIST[kind].size
	var sideways := posmod(turns, 2) == 1
	var deep := (size.x if sideways else size.z) * 0.5
	var wide := (size.z if sideways else size.x) * 0.5
	var room := maxf(0.0, Pieces.CELL * 0.5 - wide - 0.06)
	var shift := clampf(snappedf((at - middle).dot(along), 0.25), -room, room)
	var pos := middle + out * (Pieces.CELL * 0.5 - GAP - deep) + along * shift
	pos.y = floor_y
	# Older seats face their -Z (you sit looking that way), so their backs are at +Z.
	var info: Dictionary = Pieces.LIST[kind]
	var flip := PI if info.has("seat") and kind not in Homely.SEAT_IN and kind not in RoomFurniture.SEAT_IN else 0.0
	return [pos, atan2(-out.x, -out.z) + flip + turns * PI * 0.5]


## Sets the builder's spot when the piece fits against a wall there. False leaves it be.
static func place(builder: Builder, kind: String, at: Vector3) -> bool:
	if not fits(kind):
		return false
	var base := builder.player.world.base
	var spot := site(base, kind, at, builder._pos.y, builder._turns)
	if spot.is_empty() or not base.why_not(kind, Vector3i.ZERO, 0, spot[0], spot[1]).is_empty():
		return false
	builder._pos = spot[0]
	builder._yaw = spot[1]
	builder.why = ""
	return true


## Boards that stand on two legs, and need none with a wall behind them.
const HANGS := ["trophy", "tool_wall", LivelyData.NEON]


static func on_wall(base: Base, p: Base.Piece) -> bool:
	var back := -Basis(Vector3.UP, p.yaw).z
	var at := p.pos + back * (float(Pieces.LIST[p.kind].size.z) * 0.5 + GAP)
	var c := Pieces.cell_of(p.pos + Vector3.UP * 0.2)
	for d in 4:
		var out := Vector3(Pieces.DIRS[d])
		if back.dot(out) < 0.99:
			continue
		var wall := base.piece_in(Base.edge_key(c, d))
		return wall != null and Pieces.role(wall.kind) in ["wall", "window"] and absf((at - Pieces.center(c)).dot(out) - Pieces.CELL * 0.5) < 0.09
	return false


## A wall came or went: whatever hangs there gets its legs back, or loses them.
static func wall_changed(base: Base, wall: Base.Piece) -> void:
	var mid := Pieces.center(wall.cell)
	for p: Base.Piece in base.pieces.values():
		if p.kind in HANGS and p.node != null and p.pos.distance_squared_to(mid) < 20.0 and p.parts.get("hung", false) != on_wall(base, p):
			base._model(p)
